import CoreGraphics
import Foundation

nonisolated enum LevelControlError: Error, Equatable {
    /// There is nothing to control right now: no such hardware, or the system no longer offers the call.
    case unavailable
    /// The system refused the new value.
    case rejected
}

/// Something with a level from 0 to 1 that a pair of hardware keys moves: the display's brightness, the
/// keyboard's backlight. A protocol because the real ones change the Mac, which no test may do.
protocol LevelControl {
    /// Nil when the level cannot be changed right now. A key whose control answers nil stays with macOS.
    var level: Double? { get }
    func setLevel(_ level: Double) throws(LevelControlError)
}

/// The output volume: a level that can also be silenced without losing where it was.
protocol VolumeControl: LevelControl {
    /// Nil when the output cannot be muted.
    var isMuted: Bool? { get }
    func setMuted(_ isMuted: Bool) throws(LevelControlError)
}

/// The volume of whichever device sound plays through, read and set through CoreAudio.
struct OutputVolumeControl: VolumeControl {
    var level: Double? { AudioOutputDevice.current?.volume }
    var isMuted: Bool? { AudioOutputDevice.current?.isMuted }

    func setLevel(_ level: Double) throws(LevelControlError) {
        guard let device = AudioOutputDevice.current else { throw .unavailable }
        do {
            try device.setVolume(level)
        } catch {
            throw error == .noSuchControl ? .unavailable : .rejected
        }
    }

    func setMuted(_ isMuted: Bool) throws(LevelControlError) {
        guard let device = AudioOutputDevice.current else { throw .unavailable }
        do {
            try device.setMuted(isMuted)
        } catch {
            throw error == .noSuchControl ? .unavailable : .rejected
        }
    }
}

/// The brightness of the built-in display (or the main one on a Mac without it).
///
/// macOS has no public call for this. `DisplayServices` is a private framework, so every symbol is looked
/// up at run time and a missing one makes the control unavailable instead of stopping the app; the keys
/// then stay with macOS. Checked on macOS 27.2: the three symbols exist and the read returns the level.
final class DisplayBrightnessControl: LevelControl {
    private typealias Reader = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias Writer = @convention(c) (CGDirectDisplayID, Float) -> Int32
    private typealias Probe = @convention(c) (CGDirectDisplayID) -> Bool

    private static let frameworkPath = "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices"

    private let reader: Reader?
    private let writer: Writer?
    private let probe: Probe?

    init() {
        let handle = dlopen(Self.frameworkPath, RTLD_LAZY)
        // The casts give each looked-up address the C signature it has in the framework.
        reader = dlsym(handle, "DisplayServicesGetBrightness").map { unsafeBitCast($0, to: Reader.self) }
        writer = dlsym(handle, "DisplayServicesSetBrightness").map { unsafeBitCast($0, to: Writer.self) }
        probe = dlsym(handle, "DisplayServicesCanChangeBrightness").map { unsafeBitCast($0, to: Probe.self) }
    }

    var level: Double? {
        guard let reader, writer != nil, let display = Self.display, probe?(display) == true else { return nil }
        var value: Float = 0
        guard reader(display, &value) == 0 else { return nil }
        return Double(min(max(value, 0), 1))
    }

    func setLevel(_ level: Double) throws(LevelControlError) {
        guard let writer, let display = Self.display else { throw .unavailable }
        guard writer(display, Float(min(max(level, 0), 1))) == 0 else { throw .rejected }
    }

    /// The brightness keys belong to the built-in panel; an external display rarely accepts the call.
    private static var display: CGDirectDisplayID? {
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(0, nil, &count) == .success, count > 0 else { return nil }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetOnlineDisplayList(count, &displays, &count) == .success else { return nil }
        return displays.first { CGDisplayIsBuiltin($0) != 0 } ?? CGMainDisplayID()
    }
}
