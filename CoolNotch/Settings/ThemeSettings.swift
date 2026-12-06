import Foundation
import Observation

/// The look of the panel: which lofi palette, and which of its textures are on.
@Observable
final class ThemeSettings {
    private enum Keys {
        /// A new key on purpose: palettes picked under the old `theme.palette` key predate Frost, the
        /// look CoolNotch is named for, so everyone starts on it once. A pick made from now on is kept.
        static let palette = SettingKey(name: "theme.lofiPalette", defaultValue: LofiPaletteName.frost)
        static let showsGrain = SettingKey(name: "theme.showsGrain", defaultValue: true)
        static let showsRain = SettingKey(name: "theme.showsRain", defaultValue: true)
        static let isGlowEnabled = SettingKey(name: "theme.glowEnabled", defaultValue: true)
    }

    @ObservationIgnored private let defaults: UserDefaults

    var palette: LofiPaletteName {
        didSet { defaults.set(palette, for: Keys.palette) }
    }
    var showsGrain: Bool {
        didSet { defaults.set(showsGrain, for: Keys.showsGrain) }
    }
    /// Rain streaks behind the open nook. They only run while the nook is open and visible.
    var showsRain: Bool {
        didSet { defaults.set(showsRain, for: Keys.showsRain) }
    }
    /// The notch glows a few times when something needs attention (a timer ends, Claude asks for permission).
    var isGlowEnabled: Bool {
        didSet { defaults.set(isGlowEnabled, for: Keys.isGlowEnabled) }
    }

    var theme: LofiTheme {
        LofiTheme(palette: .named(palette), showsGrain: showsGrain)
    }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        palette = defaults.value(for: Keys.palette)
        showsGrain = defaults.value(for: Keys.showsGrain)
        showsRain = defaults.value(for: Keys.showsRain)
        isGlowEnabled = defaults.value(for: Keys.isGlowEnabled)
    }

    func resetToDefaults() {
        palette = Keys.palette.defaultValue
        showsGrain = Keys.showsGrain.defaultValue
        showsRain = Keys.showsRain.defaultValue
        isGlowEnabled = Keys.isGlowEnabled.defaultValue
    }
}
