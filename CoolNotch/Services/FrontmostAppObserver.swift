import AppKit
import Observation

/// The app in front, from NSWorkspace activation notifications: the system tells us when it changes, so there
/// is no polling. Only listens while at least one app rule exists.
@Observable
final class FrontmostAppObserver {
    private(set) var bundleID: String?

    @ObservationIgnored private var token: NSObjectProtocol?

    func start() {
        guard token == nil else { return }
        bundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        token = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] notification in
            let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            let bundleID = app?.bundleIdentifier
            MainActor.assumeIsolated { self?.bundleID = bundleID }
        }
    }

    func stop() {
        if let token {
            NSWorkspace.shared.notificationCenter.removeObserver(token)
        }
        token = nil
        bundleID = nil
    }
}
