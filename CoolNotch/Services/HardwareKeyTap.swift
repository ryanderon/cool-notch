import AppKit
import CoreGraphics
import OSLog

nonisolated enum HardwareKeyTapError: Error, Equatable {
    /// CoolNotch is not listed under Privacy & Security › Accessibility.
    case notTrusted
    /// macOS refused the tap although the permission is there.
    case tapRefused
}

/// Sits in front of macOS for the volume, brightness, and keyboard backlight keys. Each press is offered to
/// `keyPressed`; a press it takes never reaches macOS, so the system changes nothing and shows nothing.
/// Needs the Accessibility permission, which is what macOS asks of any app that may withhold an event.
///
/// Cost: the callback runs for system-defined events only (these keys and a handful of others), never
/// for typing or the pointer. Stop point: `stop()` removes the tap.
final class HardwareKeyTap {
    /// `NX_SYSDEFINED` from `<IOKit/hidsystem/IOLLEvent.h>`; CGEventType has no case for it.
    private static let systemDefinedEventType: UInt32 = 14

    /// Returns true to keep the press from macOS.
    var keyPressed: ((HardwareKeyPress) -> Bool)?

    private var tap: CFMachPort?
    private var source: CFRunLoopSource?

    var isRunning: Bool { tap != nil }

    func start() throws(HardwareKeyTapError) {
        guard tap == nil else { return }
        guard AccessibilityTrust.isGranted else { throw .notTrusted }
        let callback: CGEventTapCallBack = { _, type, event, context in
            guard let context else { return Unmanaged.passUnretained(event) }
            let tap = Unmanaged<HardwareKeyTap>.fromOpaque(context).takeUnretainedValue()
            // The tap's source is on the main run loop, so this is the main thread.
            let isTaken = MainActor.assumeIsolated { tap.takes(event, of: type) }
            return isTaken ? nil : Unmanaged.passUnretained(event)
        }
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: CGEventMask(1) << Self.systemDefinedEventType,
            callback: callback, userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { throw .tapRefused }
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        self.tap = tap
        self.source = source
    }

    func stop() {
        guard let tap else { return }
        CGEvent.tapEnable(tap: tap, enable: false)
        if let source {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        CFMachPortInvalidate(tap)
        self.tap = nil
        source = nil
    }

    private func takes(_ event: CGEvent, of type: CGEventType) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            // macOS switches a tap off when its callback was slow once; without this the keys would
            // quietly go back to the system for good.
            if let tap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return false
        }
        guard type.rawValue == Self.systemDefinedEventType, let press = Self.press(from: event) else { return false }
        return keyPressed?(press) ?? false
    }

    private static func press(from event: CGEvent) -> HardwareKeyPress? {
        guard let keyEvent = NSEvent(cgEvent: event),
              Int(keyEvent.subtype.rawValue) == HardwareKeyPress.eventSubtype else { return nil }
        let flags = keyEvent.modifierFlags
        return HardwareKeyPress(
            data1: keyEvent.data1,
            modifiers: HardwareKeyModifiers(isOptionDown: flags.contains(.option), isShiftDown: flags.contains(.shift))
        )
    }
}
