import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct AppRuleTests {
    private let keynote = AppRule(bundleID: "com.apple.iWork.Keynote", appName: "Keynote", action: .hideNotch)
    private let xcode = AppRule(bundleID: "com.apple.dt.Xcode", appName: "Xcode", action: .hideCompanions)

    @Test func onlyTheFrontmostAppsRulesApply() {
        let effect = AppRuleEffect(frontmostBundleID: "com.apple.dt.Xcode", rules: [keynote, xcode])
        #expect(effect == AppRuleEffect(hidesCompanions: true))
    }

    @Test func noFrontmostAppMeansNoEffect() {
        #expect(AppRuleEffect(frontmostBundleID: nil, rules: [keynote]) == .none)
        #expect(AppRuleEffect(frontmostBundleID: "com.other", rules: [keynote]) == .none)
    }

    @Test func addingAnAppAgainReplacesItsRule() throws {
        let settings = AppRuleSettings(defaults: try makeIsolatedDefaults())
        settings.add(keynote)
        var replacement = keynote
        replacement.action = .hideLiveActivities
        settings.add(replacement)
        #expect(settings.rules == [replacement])
    }

    @Test func hiddenActivitiesKeepTheNotchClosed() throws {
        let settings = SettingsStore(defaults: try makeIsolatedDefaults())
        let coordinator = ActivityCoordinator(settings: settings)
        coordinator.post(.newUpdate(version: "2.0"), lifetime: .ongoing)
        coordinator.updateScreen(ScreenContext(hasNotch: true, isFullscreenActive: false, hidesActivities: true))
        #expect(coordinator.presentation == .closed)
        coordinator.updateScreen(ScreenContext(hasNotch: true, isFullscreenActive: false, hidesActivities: false))
        #expect(coordinator.presentation == .liveActivity(.newUpdate(version: "2.0")))
    }
}
