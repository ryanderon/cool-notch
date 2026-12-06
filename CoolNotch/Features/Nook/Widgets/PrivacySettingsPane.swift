import AppKit

enum PrivacySettingsPane: String {
    case calendars = "Privacy_Calendars"
    case camera = "Privacy_Camera"
}

extension NSWorkspace {
    /// Opens a pane of System Settings > Privacy & Security, where the user grants what a widget needs.
    func openPrivacySettings(_ pane: PrivacySettingsPane) {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane.rawValue)") else {
            return
        }
        open(url)
    }
}
