import AppKit

/// Borderless panel that sits above the menu bar without ever activating the app.
final class NotchPanel: NSPanel {
    init() {
        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        // The notch is a dark object in any system appearance; without this, glass over a bright page turns
        // into light frosted glass and the white text on it disappears.
        appearance = NSAppearance(named: .darkAqua)
        backgroundColor = .clear
        hasShadow = false
        isMovable = false
        hidesOnDeactivate = false
        // Becomes key only when a text field (Notes, To-dos) needs keyboard input; plain clicks keep focus elsewhere.
        becomesKeyOnlyIfNeeded = true
        level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    /// Liquid Glass is only drawn live (clear, bending what is behind it) in a window that looks key; in any
    /// other window macOS replaces it with a flat frosted fill. This panel must not take key status, or it
    /// would pull the keyboard away from the app the user is typing in, so it only answers AppKit's
    /// appearance question. `hasKeyAppearance` is an undocumented `NSWindow` method: if a future macOS stops
    /// asking it, nothing breaks, the glass just falls back to the frosted look until this is revisited.
    /// Verified on macOS 26.5 against a real key window; `isKeyWindow`, `isMainWindow`, and the SwiftUI
    /// `appearsActive` / `materialActiveAppearance` environment values do not have this effect.
    @objc func hasKeyAppearance() -> Bool {
        true
    }

    /// The panel deliberately overlaps the menu bar; AppKit must never nudge it down, or the notch would
    /// jump and every later frame update would fight the correction.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }

    /// The panel never activates the app, so the Edit menu's shortcuts never fire; the standard editing
    /// commands are sent to the focused text field directly.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if let action = EditingShortcut.action(for: event), NSApp.sendAction(action, to: nil, from: self) {
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

/// ⌘A, ⌘C, ⌘V, ⌘X, ⌘Z and ⇧⌘Z, mapped to the responder-chain actions a text field understands.
enum EditingShortcut {
    static func action(for event: NSEvent) -> Selector? {
        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        return action(key: event.charactersIgnoringModifiers?.lowercased() ?? "", modifiers: modifiers)
    }

    static func action(key: String, modifiers: NSEvent.ModifierFlags) -> Selector? {
        switch (key, modifiers) {
        case ("a", .command): #selector(NSResponder.selectAll(_:))
        case ("c", .command): #selector(NSText.copy(_:))
        case ("v", .command): #selector(NSText.paste(_:))
        case ("x", .command): #selector(NSText.cut(_:))
        case ("z", .command): Selector(("undo:"))
        case ("z", [.command, .shift]): Selector(("redo:"))
        default: nil
        }
    }
}
