import AppKit
import Carbon

/// What kind of key was pressed. Never which character: the eyes only need the rhythm.
enum TypedKey: Equatable {
    case character
    case backspace
    case enter
    case save
    case undo
    case copy
    case paste
}

/// Notices typing anywhere on the Mac through a global key-down monitor. macOS only delivers key events to
/// apps the user trusted under Privacy & Security › Accessibility, so this does nothing until then. Events are
/// classified by key code and modifiers and dropped immediately; text is never read or stored. Exists only
/// while the eyes are visible and "React to typing" is on.
final class KeyboardActivityMonitor {
    nonisolated private static let backspaceKeyCode: UInt16 = 51
    nonisolated private static let forwardDeleteKeyCode: UInt16 = 117
    nonisolated private static let returnKeyCodes: Set<UInt16> = [36, 76]

    var keyWasTyped: ((TypedKey) -> Void)?
    private var monitor: Any?

    var isRunning: Bool { monitor != nil }

    static var isTrusted: Bool { AccessibilityTrust.isGranted }

    static func requestTrust() {
        AccessibilityTrust.request()
    }

    /// Password fields turn on Secure Event Input, which also hides their keystrokes from this monitor.
    static var isSecureInputActive: Bool { IsSecureEventInputEnabled() }

    func start() {
        guard monitor == nil, Self.isTrusted else { return }
        monitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let key = Self.classify(keyCode: event.keyCode, modifiers: event.modifierFlags,
                                          characters: event.charactersIgnoringModifiers) else { return }
            MainActor.assumeIsolated { self?.keyWasTyped?(key) }
        }
    }

    func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
    }

    /// The command-key letter is only compared against s/z/c/v; nothing typed is kept.
    nonisolated static func classify(keyCode: UInt16, modifiers: NSEvent.ModifierFlags, characters: String?) -> TypedKey? {
        let flags = modifiers.intersection(.deviceIndependentFlagsMask)
        if flags.contains(.command) {
            switch characters?.lowercased() {
            case "s": return .save
            case "z": return .undo
            case "c", "x": return .copy
            case "v": return .paste
            default: return nil
            }
        }
        if keyCode == backspaceKeyCode || keyCode == forwardDeleteKeyCode { return .backspace }
        if returnKeyCodes.contains(keyCode) { return .enter }
        return flags.contains(.control) ? nil : .character
    }
}
