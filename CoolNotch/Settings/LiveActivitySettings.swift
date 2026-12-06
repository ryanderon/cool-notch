import Foundation
import Observation

enum MediaEffect: String, CaseIterable, Identifiable {
    case equalizer
    case peakBars
    case ledMatrix

    var id: Self { self }

    var title: String {
        switch self {
        case .equalizer: "Equalizer"
        case .peakBars: "Peak Bars"
        case .ledMatrix: "LED Matrix"
        }
    }
}

@Observable
final class LiveActivitySettings {
    static let inactivityTimeoutRange = 3...60
    static let sidePaddingRange = 0...60
    static let paddingYRange = 0...12
    static let albumCornerRadiusRange = 0...12

    private enum Keys {
        static let isEnabled = SettingKey(name: "liveActivities.enabled", defaultValue: true)
        static let hideOnNonNotched = SettingKey(name: "liveActivities.hideOnNonNotched", defaultValue: false)
        static let inactivityTimeout = SettingKey(name: "liveActivities.inactivityTimeout", defaultValue: 10)
        static let albumLeft = SettingKey(name: "liveActivities.padding.albumLeft", defaultValue: 8)
        static let albumRight = SettingKey(name: "liveActivities.padding.albumRight", defaultValue: 8)
        static let equalizerLeft = SettingKey(name: "liveActivities.padding.equalizerLeft", defaultValue: 8)
        static let equalizerRight = SettingKey(name: "liveActivities.padding.equalizerRight", defaultValue: 8)
        static let paddingY = SettingKey(name: "liveActivities.padding.y", defaultValue: 5)
        static let isInteractive = SettingKey(name: "liveActivities.interactive", defaultValue: true)
        static let quickPeek = SettingKey(name: "liveActivities.quickPeek", defaultValue: true)
        static let unhideAutomatically = SettingKey(name: "liveActivities.unhideAutomatically", defaultValue: true)
        static let showSongChange = SettingKey(name: "liveActivities.showSongChange", defaultValue: false)
        static let visibleInFullscreen = SettingKey(
            name: "liveActivities.showInFullscreen",
            defaultValue: Set(LiveActivityKind.allCases)
        )
        static let enabledKinds = SettingKey(
            name: "liveActivities.enabledKinds",
            defaultValue: Set<LiveActivityKind>([.media, .filesTray, .newUpdate, .claudeCode, .volume, .brightness])
        )
        static let albumCornerRadius = SettingKey(name: "liveActivities.media.albumCornerRadius", defaultValue: 5)
        /// A new key on purpose: choices made under the old `effectType` key predate the equalizer, so
        /// everyone starts on it once. A choice made from now on is kept.
        static let mediaEffect = SettingKey(name: "liveActivities.media.effect", defaultValue: MediaEffect.equalizer)
        static let coloredEffects = SettingKey(name: "liveActivities.media.coloredEffects", defaultValue: true)
        static let replacesSystemHUD = SettingKey(name: "liveActivities.hardwareKeys.replaceSystem", defaultValue: false)
    }

    @ObservationIgnored private let defaults: UserDefaults

    var isEnabled: Bool {
        didSet { defaults.set(isEnabled, for: Keys.isEnabled) }
    }
    var hideOnNonNotched: Bool {
        didSet { defaults.set(hideOnNonNotched, for: Keys.hideOnNonNotched) }
    }
    var inactivityTimeout: Int {
        didSet { defaults.set(inactivityTimeout, for: Keys.inactivityTimeout) }
    }
    /// Points from the shape's left edge to the album (or whatever sits left of the notch).
    var albumLeft: Int {
        didSet { defaults.set(albumLeft, for: Keys.albumLeft) }
    }
    /// Points from the album to the notch.
    var albumRight: Int {
        didSet { defaults.set(albumRight, for: Keys.albumRight) }
    }
    /// Points from the notch to the equalizer (or whatever sits right of the notch).
    var equalizerLeft: Int {
        didSet { defaults.set(equalizerLeft, for: Keys.equalizerLeft) }
    }
    /// Points from the equalizer to the shape's right edge.
    var equalizerRight: Int {
        didSet { defaults.set(equalizerRight, for: Keys.equalizerRight) }
    }
    /// Points above and below the content. The bar is as tall as the notch, so more padding means
    /// smaller artwork and a smaller equalizer.
    var paddingY: Int {
        didSet { defaults.set(paddingY, for: Keys.paddingY) }
    }
    var isInteractive: Bool {
        didSet { defaults.set(isInteractive, for: Keys.isInteractive) }
    }
    var quickPeek: Bool {
        didSet { defaults.set(quickPeek, for: Keys.quickPeek) }
    }
    var unhideAutomatically: Bool {
        didSet { defaults.set(unhideAutomatically, for: Keys.unhideAutomatically) }
    }
    var showSongChange: Bool {
        didSet { defaults.set(showSongChange, for: Keys.showSongChange) }
    }
    var visibleInFullscreen: Set<LiveActivityKind> {
        didSet { defaults.setEncoded(visibleInFullscreen, for: Keys.visibleInFullscreen) }
    }
    var enabledKinds: Set<LiveActivityKind> {
        didSet { defaults.setEncoded(enabledKinds, for: Keys.enabledKinds) }
    }
    var albumCornerRadius: Int {
        didSet { defaults.set(albumCornerRadius, for: Keys.albumCornerRadius) }
    }
    var mediaEffect: MediaEffect {
        didSet { defaults.set(mediaEffect, for: Keys.mediaEffect) }
    }
    var coloredEffects: Bool {
        didSet { defaults.set(coloredEffects, for: Keys.coloredEffects) }
    }
    /// While on, CoolNotch takes the volume, brightness, and keyboard backlight keys from macOS, so the
    /// notch is the only display of their level. Off by default: it needs the Accessibility permission.
    var replacesSystemHUD: Bool {
        didSet { defaults.set(replacesSystemHUD, for: Keys.replacesSystemHUD) }
    }

    /// The keys are only taken while their level has somewhere to show.
    var takesHardwareKeys: Bool {
        replacesSystemHUD && (isKindEnabled(.volume) || isKindEnabled(.brightness))
    }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        isEnabled = defaults.value(for: Keys.isEnabled)
        hideOnNonNotched = defaults.value(for: Keys.hideOnNonNotched)
        inactivityTimeout = defaults.value(for: Keys.inactivityTimeout)
        albumLeft = Self.clamped(defaults.value(for: Keys.albumLeft), to: Self.sidePaddingRange)
        albumRight = Self.clamped(defaults.value(for: Keys.albumRight), to: Self.sidePaddingRange)
        equalizerLeft = Self.clamped(defaults.value(for: Keys.equalizerLeft), to: Self.sidePaddingRange)
        equalizerRight = Self.clamped(defaults.value(for: Keys.equalizerRight), to: Self.sidePaddingRange)
        paddingY = Self.clamped(defaults.value(for: Keys.paddingY), to: Self.paddingYRange)
        isInteractive = defaults.value(for: Keys.isInteractive)
        quickPeek = defaults.value(for: Keys.quickPeek)
        unhideAutomatically = defaults.value(for: Keys.unhideAutomatically)
        showSongChange = defaults.value(for: Keys.showSongChange)
        visibleInFullscreen = defaults.decodedValue(for: Keys.visibleInFullscreen)
        enabledKinds = defaults.decodedValue(for: Keys.enabledKinds)
        albumCornerRadius = defaults.value(for: Keys.albumCornerRadius)
        mediaEffect = defaults.value(for: Keys.mediaEffect)
        coloredEffects = defaults.value(for: Keys.coloredEffects)
        replacesSystemHUD = defaults.value(for: Keys.replacesSystemHUD)
    }

    /// The five spacing values as the layout wants them.
    var insets: LiveActivityInsets {
        LiveActivityInsets(
            leadingOuter: CGFloat(albumLeft), leadingInner: CGFloat(albumRight),
            trailingInner: CGFloat(equalizerLeft), trailingOuter: CGFloat(equalizerRight),
            vertical: CGFloat(paddingY)
        )
    }

    private static func clamped(_ value: Int, to range: ClosedRange<Int>) -> Int {
        min(max(value, range.lowerBound), range.upperBound)
    }

    func isKindEnabled(_ kind: LiveActivityKind) -> Bool {
        isEnabled && enabledKinds.contains(kind)
    }

    func resetToDefaults() {
        isEnabled = Keys.isEnabled.defaultValue
        hideOnNonNotched = Keys.hideOnNonNotched.defaultValue
        inactivityTimeout = Keys.inactivityTimeout.defaultValue
        albumLeft = Keys.albumLeft.defaultValue
        albumRight = Keys.albumRight.defaultValue
        equalizerLeft = Keys.equalizerLeft.defaultValue
        equalizerRight = Keys.equalizerRight.defaultValue
        paddingY = Keys.paddingY.defaultValue
        isInteractive = Keys.isInteractive.defaultValue
        quickPeek = Keys.quickPeek.defaultValue
        unhideAutomatically = Keys.unhideAutomatically.defaultValue
        showSongChange = Keys.showSongChange.defaultValue
        visibleInFullscreen = Keys.visibleInFullscreen.defaultValue
        enabledKinds = Keys.enabledKinds.defaultValue
        albumCornerRadius = Keys.albumCornerRadius.defaultValue
        mediaEffect = Keys.mediaEffect.defaultValue
        coloredEffects = Keys.coloredEffects.defaultValue
        replacesSystemHUD = Keys.replacesSystemHUD.defaultValue
    }
}
