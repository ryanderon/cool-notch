import Foundation
import Observation

enum EyeStyle: String, CaseIterable, Identifiable {
    /// Eyeballs with a glossy pupil and curved lids.
    case googly
    /// Capsules without an eyeball. Saved as "glow", the name it had before the lofi look removed its glow.
    case pill = "glow"
    /// Tinted eyes with slit pupils.
    case cat
    /// Heart-shaped pupils.
    case hearts
    /// Permanently heavy lids.
    case sleepy
    /// Blocky eyes that match the pixel-art pet, moving in steps.
    case pixel

    var id: Self { self }

    var title: String {
        switch self {
        case .googly: "Googly"
        case .pill: "Pill"
        case .cat: "Cat"
        case .hearts: "Hearts"
        case .sleepy: "Sleepy"
        case .pixel: "Pixel"
        }
    }

    /// Whether the style has a part colored by the tint; the others are palette paper and ink only.
    var usesTint: Bool {
        switch self {
        case .pill, .cat: true
        case .googly, .hearts, .sleepy, .pixel: false
        }
    }
}

@Observable
final class EyeSettings {
    private enum Keys {
        static let isEnabled = SettingKey(name: "eye.enabled", defaultValue: false)
        static let showWhenClosed = SettingKey(name: "eye.showWhenClosed", defaultValue: true)
        static let showWhenOpen = SettingKey(name: "eye.showWhenOpen", defaultValue: true)
        static let blinks = SettingKey(name: "eye.blink", defaultValue: true)
        static let sleepsWhenIdle = SettingKey(name: "eye.sleepWhenIdle", defaultValue: true)
        static let style = SettingKey(name: "eye.style", defaultValue: EyeStyle.googly)
        static let tint = SettingKey(name: "eye.glowColor", defaultValue: EyeTint.accent)
        static let reactsToTyping = SettingKey(name: "eye.reactsToTyping", defaultValue: false)
        static let reactsToActivity = SettingKey(name: "eye.reactsToActivity", defaultValue: true)
    }

    @ObservationIgnored private let defaults: UserDefaults

    var isEnabled: Bool {
        didSet { defaults.set(isEnabled, for: Keys.isEnabled) }
    }
    var showWhenClosed: Bool {
        didSet { defaults.set(showWhenClosed, for: Keys.showWhenClosed) }
    }
    var showWhenOpen: Bool {
        didSet { defaults.set(showWhenOpen, for: Keys.showWhenOpen) }
    }
    var blinks: Bool {
        didSet { defaults.set(blinks, for: Keys.blinks) }
    }
    var sleepsWhenIdle: Bool {
        didSet { defaults.set(sleepsWhenIdle, for: Keys.sleepsWhenIdle) }
    }

    var style: EyeStyle {
        didSet { defaults.set(style, for: Keys.style) }
    }
    /// The palette role that colors Pill eyes and a cat's iris.
    var tint: EyeTint {
        didSet { defaults.set(tint, for: Keys.tint) }
    }
    /// Worry when Claude Code asks for permission or the notch glows for something urgent; a smile when
    /// Claude finishes.
    var reactsToActivity: Bool {
        didSet { defaults.set(reactsToActivity, for: Keys.reactsToActivity) }
    }
    /// Off by default: it needs Accessibility permission to see key presses.
    var reactsToTyping: Bool {
        didSet { defaults.set(reactsToTyping, for: Keys.reactsToTyping) }
    }

    var isShownWhenClosed: Bool { isEnabled && showWhenClosed }
    var isShownWhenOpen: Bool { isEnabled && showWhenOpen }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        isEnabled = defaults.value(for: Keys.isEnabled)
        showWhenClosed = defaults.value(for: Keys.showWhenClosed)
        showWhenOpen = defaults.value(for: Keys.showWhenOpen)
        blinks = defaults.value(for: Keys.blinks)
        sleepsWhenIdle = defaults.value(for: Keys.sleepsWhenIdle)
        style = defaults.value(for: Keys.style)
        tint = defaults.value(for: Keys.tint)
        reactsToTyping = defaults.value(for: Keys.reactsToTyping)
        reactsToActivity = defaults.value(for: Keys.reactsToActivity)
    }

    func resetToDefaults() {
        isEnabled = Keys.isEnabled.defaultValue
        showWhenClosed = Keys.showWhenClosed.defaultValue
        showWhenOpen = Keys.showWhenOpen.defaultValue
        blinks = Keys.blinks.defaultValue
        sleepsWhenIdle = Keys.sleepsWhenIdle.defaultValue
        style = Keys.style.defaultValue
        tint = Keys.tint.defaultValue
        reactsToTyping = Keys.reactsToTyping.defaultValue
        reactsToActivity = Keys.reactsToActivity.defaultValue
    }
}
