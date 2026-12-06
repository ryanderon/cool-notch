import AppKit
import OSLog
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model: AppModel
    private let settingsScene: NSHostingSceneRepresentation<Settings<SettingsView>>
    private var windowController: NotchWindowController?

    override init() {
        let model = AppModel(settings: SettingsStore(defaults: Self.settingsDefaults()))
        self.model = model
        settingsScene = NSHostingSceneRepresentation {
            Settings {
                SettingsView(model: model)
            }
        }
        super.init()
        model.openSettings = { [weak self] in self?.openSettings() }
    }

    /// UI tests click real switches, so they get throwaway settings and the user's own stay untouched.
    private static func settingsDefaults() -> UserDefaults {
        let suiteName = "\(AppIdentity.bundleIdentifier).uiTesting"
        guard CommandLine.arguments.contains("-uiTestingSettings"), let isolated = UserDefaults(suiteName: suiteName) else {
            return .standard
        }
        isolated.removePersistentDomain(forName: suiteName)
        return isolated
    }

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApplication.shared.addSceneRepresentation(settingsScene)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        applyLaunchAtLoginDefaultOnFirstRun()
        model.start()
        windowController = NotchWindowController(model: model)
        // UI tests have no menu to open Settings from; the app has no Dock icon or main menu.
        if CommandLine.arguments.contains("-openSettingsOnLaunch") {
            openSettings()
        }
        presentRequestedTab()
    }

    /// Coming back from System Settings is when a permission granted there can first be noticed, so the
    /// sources that were waiting for one are started here instead of by a timer that keeps asking.
    func applicationDidBecomeActive(_ notification: Notification) {
        model.refreshSystemSources()
    }

    func applicationWillTerminate(_ notification: Notification) {
        model.flushPendingSaves()
        // Removes the hook socket file, so Claude Code's hooks fail fast instead of meeting a dead socket.
        model.claude.stop()
    }

    /// `-presentOnLaunch nook|music|calendar|tray|claude|teleprompter` opens that presentation right away, so a screenshot
    /// or UI test can check the panel without moving the pointer onto the notch.
    private func presentRequestedTab() {
        switch UserDefaults.standard.string(forKey: "presentOnLaunch") {
        case "nook": model.coordinator.open(.nook)
        case "music": model.coordinator.open(.music)
        case "calendar": model.coordinator.open(.calendar)
        case "tray": model.coordinator.open(.tray)
        case "claude": model.coordinator.open(.claude)
        case "teleprompter": model.coordinator.showTeleprompter()
        default: break
        }
    }

    private func openSettings() {
        // Without a Dock icon the app is never active on its own, so the window would open behind others.
        NSApplication.shared.activate()
        settingsScene.environment.openSettings()
    }

    private func applyLaunchAtLoginDefaultOnFirstRun() {
        let general = model.settings.general
        guard !general.hasAppliedLaunchAtLoginDefault else { return }
        general.hasAppliedLaunchAtLoginDefault = true
        do {
            try LaunchAtLogin().enable()
        } catch {
            Logger.app.error("Could not enable launch at login: \(error.localizedDescription, privacy: .public)")
        }
    }
}
