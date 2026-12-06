import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct NookBackgroundSettingsTests {
    @Test func earlierTranslucentChoiceCarriesOver() throws {
        let defaults = try makeIsolatedDefaults()
        defaults.set(true, forKey: "general.translucentBackground")
        #expect(GeneralSettings(defaults: defaults).nookBackground == .translucent)
    }

    @Test func newChoiceWinsOverTheOldToggle() throws {
        let defaults = try makeIsolatedDefaults()
        defaults.set(true, forKey: "general.translucentBackground")
        GeneralSettings(defaults: defaults).nookBackground = .liquidGlass
        #expect(GeneralSettings(defaults: defaults).nookBackground == .liquidGlass)
    }
}
