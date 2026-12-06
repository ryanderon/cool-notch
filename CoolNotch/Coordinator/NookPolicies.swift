import Foundation

/// Which tab an open that names none lands on. Pure, so the precedence of the two settings is easy to test.
struct OpenTabPolicy: Equatable {
    let opensTrayWhenFilled: Bool
    let remembersLastTab: Bool

    func tab(lastOpenedTab: NookTab, trayHasFiles: Bool) -> NookTab {
        if opensTrayWhenFilled && trayHasFiles { return .tray }
        return remembersLastTab ? lastOpenedTab : .nook
    }
}

/// Which events close the open nook. Pure, so every combination is easy to test.
struct NookClosePolicy: Equatable {
    let behavior: NookCloseBehavior
    /// Typing, a game, or a chat in progress.
    let isHeld: Bool
    /// "Lock open after typing": only the close button or a swipe ends it.
    let isLocked: Bool

    var closesOnPointerExit: Bool { behavior == .pointerLeaves && !isHeld && !isLocked }
    var closesOnClickOutside: Bool { behavior != .manual && !isLocked }
    var closesOnAppSwitch: Bool { behavior != .manual && !isLocked }
}
