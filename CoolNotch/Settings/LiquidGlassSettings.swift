import Foundation
import Observation

/// What colors the glass. The amount is `darkness`.
enum GlassTint: String, CaseIterable, Identifiable {
    /// The palette's near-black floor color.
    case ink
    case black
    /// The palette's ink warmed with its accent, so the glass picks up the theme's hue.
    case accent

    var id: Self { self }

    var title: String {
        switch self {
        case .ink: "Palette"
        case .black: "Black"
        case .accent: "Accent"
        }
    }
}

/// Every dial of the Liquid Glass panel, as plain numbers the views can use without knowing how they
/// are stored.
struct GlassRecipe: Equatable {
    /// Clear glass bends the backdrop and barely blurs it; the other kind is the system's frosted glass.
    var isClear: Bool
    var tint: GlassTint
    /// Tint strength, 0 to 1.
    var darkness: Double
    /// How much a dark layer over the glass hides what is behind the panel, 0 (see-through) to 1 (solid).
    var opacity: Double
    /// How far below the bar row the black top dissolves into the glass, in points.
    var topFade: CGFloat
    /// Strength of the light line along the panel's edge, 0 to 1.
    var rimLight: Double
    /// Glass shapes closer than this flow into each other. The panel and the tab bar sit 10 pt apart.
    var mergeDistance: CGFloat
    var isTabBarInteractive: Bool
}

/// The Liquid Glass options in Settings. Also read by the Translucent background for the values the two
/// share (darkness, rim light).
@Observable
final class LiquidGlassSettings {
    static let darknessRange = 0...95
    static let percentRange = 0...100
    static let topFadeRange = 0...120
    static let mergeDistanceRange = 0...24

    private enum Keys {
        // Darkness and clear glass keep the names they had before the other dials existed.
        static let isClear = SettingKey(name: "theme.clearGlass", defaultValue: true)
        static let darkness = SettingKey(name: "theme.glassDarkness", defaultValue: 74)
        static let tint = SettingKey(name: "glass.tint", defaultValue: GlassTint.ink)
        static let opacity = SettingKey(name: "glass.opacity", defaultValue: 0)
        static let topFade = SettingKey(name: "glass.topFade", defaultValue: 46)
        static let rimLight = SettingKey(name: "glass.rimLight", defaultValue: 22)
        static let mergeDistance = SettingKey(name: "glass.mergeDistance", defaultValue: 8)
        static let isTabBarInteractive = SettingKey(name: "glass.interactiveTabBar", defaultValue: true)
    }

    @ObservationIgnored private let defaults: UserDefaults

    var isClear: Bool {
        didSet { defaults.set(isClear, for: Keys.isClear) }
    }
    var tint: GlassTint {
        didSet { defaults.set(tint, for: Keys.tint) }
    }
    /// Percent.
    var darkness: Int {
        didSet { defaults.set(darkness, for: Keys.darkness) }
    }
    /// Percent.
    var opacity: Int {
        didSet { defaults.set(opacity, for: Keys.opacity) }
    }
    /// Points.
    var topFade: Int {
        didSet { defaults.set(topFade, for: Keys.topFade) }
    }
    /// Percent.
    var rimLight: Int {
        didSet { defaults.set(rimLight, for: Keys.rimLight) }
    }
    /// Points.
    var mergeDistance: Int {
        didSet { defaults.set(mergeDistance, for: Keys.mergeDistance) }
    }
    var isTabBarInteractive: Bool {
        didSet { defaults.set(isTabBarInteractive, for: Keys.isTabBarInteractive) }
    }

    var recipe: GlassRecipe {
        GlassRecipe(
            isClear: isClear,
            tint: tint,
            darkness: Double(darkness) / 100,
            opacity: Double(opacity) / 100,
            topFade: CGFloat(topFade),
            rimLight: Double(rimLight) / 100,
            mergeDistance: CGFloat(mergeDistance),
            isTabBarInteractive: isTabBarInteractive
        )
    }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        isClear = defaults.value(for: Keys.isClear)
        tint = defaults.value(for: Keys.tint)
        darkness = Self.clamped(defaults.value(for: Keys.darkness), to: Self.darknessRange)
        opacity = Self.clamped(defaults.value(for: Keys.opacity), to: Self.percentRange)
        topFade = Self.clamped(defaults.value(for: Keys.topFade), to: Self.topFadeRange)
        rimLight = Self.clamped(defaults.value(for: Keys.rimLight), to: Self.percentRange)
        mergeDistance = Self.clamped(defaults.value(for: Keys.mergeDistance), to: Self.mergeDistanceRange)
        isTabBarInteractive = defaults.value(for: Keys.isTabBarInteractive)
    }

    func resetToDefaults() {
        isClear = Keys.isClear.defaultValue
        tint = Keys.tint.defaultValue
        darkness = Keys.darkness.defaultValue
        opacity = Keys.opacity.defaultValue
        topFade = Keys.topFade.defaultValue
        rimLight = Keys.rimLight.defaultValue
        mergeDistance = Keys.mergeDistance.defaultValue
        isTabBarInteractive = Keys.isTabBarInteractive.defaultValue
    }

    private static func clamped(_ value: Int, to range: ClosedRange<Int>) -> Int {
        min(max(value, range.lowerBound), range.upperBound)
    }
}
