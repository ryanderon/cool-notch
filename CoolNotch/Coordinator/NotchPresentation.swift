import Foundation

/// In tab bar order.
enum NookTab: Equatable, CaseIterable {
    case nook
    case music
    case calendar
    case tray
    case claude
}

enum NotchPresentation: Equatable {
    case closed
    case liveActivity(LiveActivity)
    case open(NookTab)
    case dropArea
    /// The script scrolling right under the camera. Unlike the nook it stays until dismissed.
    case teleprompter

    var isOpen: Bool {
        if case .open = self { return true }
        return false
    }

    /// The shape has grown into a panel, as opposed to hugging the hardware notch.
    var isExpanded: Bool {
        switch self {
        case .open, .dropArea, .teleprompter: true
        case .closed, .liveActivity: false
        }
    }
}

enum ActivityLifetime {
    /// Stays until explicitly ended (music playing, files in the tray).
    case ongoing
    /// Disappears after the inactivity timeout (charger plugged in, device connected).
    case transient
    /// Feedback for something the user is doing by hand (turning the volume): gone moments after they stop.
    case momentary
}

struct ScreenContext: Equatable {
    var hasNotch = true
    var isFullscreenActive = false
    /// An app rule for the app in front hides every live activity.
    var hidesActivities = false
}
