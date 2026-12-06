import CoreGraphics
import Foundation
import Testing
@testable import CoolNotch

/// Each test gets its own defaults domain so tests never touch the real app's settings or each other.
func makeIsolatedDefaults() throws -> UserDefaults {
    try #require(UserDefaults(suiteName: "CoolNotchTests.\(UUID().uuidString)"))
}

@MainActor
struct SettingsStoreTests {
    private let defaults: UserDefaults

    init() throws {
        defaults = try makeIsolatedDefaults()
    }

    @Test func generalDefaults() {
        let general = SettingsStore(defaults: defaults).general

        #expect(general.showInFullscreen == .notchedScreens)
        #expect(general.preferRoundButtons)
        #expect(general.nookBackground == .liquidGlass)
        #expect(!general.alwaysOpenOnHover)
        #expect(general.disableHaptics)
        #expect(general.contentPadding == 12)
        #expect(general.notchFineTune == .zero)
        #expect(general.handlerSize == CGSize(width: 184, height: 8))
        #expect(!general.handlerEnabled)
        #expect(!general.demoMode)
    }

    @Test func liveActivitySpacingDefaultsTightAndClampsStoredValues() {
        let fresh = SettingsStore(defaults: defaults).liveActivities
        #expect(fresh.insets == LiveActivityInsets(
            leadingOuter: 8, leadingInner: 8, trailingInner: 8, trailingOuter: 8, vertical: 5
        ))

        defaults.set(-40, forKey: "liveActivities.padding.albumLeft")
        defaults.set(999, forKey: "liveActivities.padding.equalizerRight")
        defaults.set(99, forKey: "liveActivities.padding.y")
        let stored = SettingsStore(defaults: defaults).liveActivities
        #expect(stored.albumLeft == LiveActivitySettings.sidePaddingRange.lowerBound)
        #expect(stored.equalizerRight == LiveActivitySettings.sidePaddingRange.upperBound)
        #expect(stored.paddingY == LiveActivitySettings.paddingYRange.upperBound)
    }

    @Test func liquidGlassDefaultsToClearDarkGlass() {
        let recipe = SettingsStore(defaults: defaults).glass.recipe

        #expect(recipe == GlassRecipe(
            isClear: true, tint: .ink, darkness: 0.74, opacity: 0, topFade: 46, rimLight: 0.22,
            mergeDistance: 8, isTabBarInteractive: true
        ))
    }

    @Test func liquidGlassClampsStoredValuesAndKeepsAnEarlierDarkness() {
        defaults.set(60, forKey: "theme.glassDarkness")
        defaults.set(500, forKey: "glass.opacity")
        defaults.set(-3, forKey: "glass.topFade")
        defaults.set("accent", forKey: "glass.tint")
        let glass = SettingsStore(defaults: defaults).glass

        #expect(glass.darkness == 60)
        #expect(glass.opacity == 100)
        #expect(glass.topFade == 0)
        #expect(glass.tint == .accent)
    }

    @Test func resettingLiquidGlassRestoresEveryDial() {
        let glass = SettingsStore(defaults: defaults).glass
        let fresh = glass.recipe
        glass.isClear = false
        glass.tint = .black
        glass.darkness = 10
        glass.opacity = 80
        glass.topFade = 100
        glass.rimLight = 0
        glass.mergeDistance = 20
        glass.isTabBarInteractive = false

        glass.resetToDefaults()

        #expect(glass.recipe == fresh)
        #expect(SettingsStore(defaults: defaults).glass.recipe == fresh)
    }

    @Test func liveActivityDefaults() {
        let liveActivities = SettingsStore(defaults: defaults).liveActivities

        #expect(liveActivities.inactivityTimeout == 10)
        #expect(liveActivities.enabledKinds == [.media, .filesTray, .newUpdate, .claudeCode, .volume, .brightness])
        #expect(liveActivities.visibleInFullscreen == Set(LiveActivityKind.allCases))
        #expect(liveActivities.mediaEffect == .equalizer)
        #expect(liveActivities.albumCornerRadius == 5)
    }

    @Test func nookDefaultsEnableMediaMirrorAndNotes() {
        let nook = SettingsStore(defaults: defaults).nook

        #expect(nook.enabledWidgets.map(\.kind) == [.mediaPlayer, .mirror, .notes])
        #expect(nook.enabledWidgets.map(\.width) == [5, 3, 5])
        #expect(nook.daysBehind == 7 && nook.daysAhead == 7)
    }

    @Test func eyeAndPetAreOffByDefault() {
        let settings = SettingsStore(defaults: defaults)

        #expect(!settings.eye.isEnabled)
        #expect(!settings.pet.isEnabled)
        #expect(settings.pet.type == nil)
        #expect(settings.shelf.trayWidth == 11 && settings.shelf.dropAreaWidth == 11)
    }

    @Test func changesPersistAcrossStores() {
        let settings = SettingsStore(defaults: defaults)
        settings.general.alwaysOpenOnHover = true
        settings.general.showInFullscreen = .never
        settings.liveActivities.enabledKinds = [.battery]
        settings.pet.type = .blob

        let reloaded = SettingsStore(defaults: defaults)

        #expect(reloaded.general.alwaysOpenOnHover)
        #expect(reloaded.general.showInFullscreen == .never)
        #expect(reloaded.liveActivities.enabledKinds == [.battery])
        #expect(reloaded.pet.type == .blob)
    }

    @Test func resetRestoresDefaultsButKeepsMarkersAndPetType() {
        let settings = SettingsStore(defaults: defaults)
        settings.general.alwaysOpenOnHover = true
        settings.general.hasAppliedLaunchAtLoginDefault = true
        settings.pet.type = .cat
        settings.nook.widgets.reverse()

        settings.resetToDefaults()

        #expect(!settings.general.alwaysOpenOnHover)
        #expect(settings.general.hasAppliedLaunchAtLoginDefault)
        #expect(settings.pet.type == .cat)
        #expect(settings.nook.widgets == NookSettings.defaultWidgets)
    }

    @Test func storedWidgetListGainsNewKindsAtTheEnd() {
        let stored = [NookWidgetPlacement(kind: .timer, isEnabled: true, width: 5)]

        let completed = NookSettings.completed(stored)

        #expect(completed.first == stored.first)
        #expect(Set(completed.map(\.kind)) == Set(NookWidgetKind.allCases))
    }

    @Test func storedWidgetsNarrowerThanTheirControlsAreWidened() {
        let stored = [NookWidgetPlacement(kind: .timer, isEnabled: true, width: 3)]

        let completed = NookSettings.completed(stored)

        #expect(completed.first?.width == 4)
    }
}
