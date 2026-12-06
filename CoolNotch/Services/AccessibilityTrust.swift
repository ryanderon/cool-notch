import ApplicationServices

/// Whether the user listed CoolNotch under Privacy & Security › Accessibility. macOS asks for it before an
/// app may see key presses or take the hardware keys.
enum AccessibilityTrust {
    static var isGranted: Bool { AXIsProcessTrusted() }

    /// Shows the system prompt that leads to the Accessibility list in System Settings.
    static func request() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }
}
