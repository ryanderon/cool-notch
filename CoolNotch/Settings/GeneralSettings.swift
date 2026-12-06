import CoreGraphics
import Foundation
import Observation

enum FullscreenVisibility: String, CaseIterable, Identifiable {
    case notchedScreens
    case allScreens
    case never

    var id: Self { self }

    var title: String {
        switch self {
        case .notchedScreens: "On notched screens"
        case .allScreens: "On all screens"
        case .never: "Never"
        }
    }
}

/// When the open nook closes by itself. Swiping up and the close button always work.
enum NookCloseBehavior: String, CaseIterable, Identifiable {
    /// Also closes on a click outside or switching apps. Stays open while typing, playing, or chatting.
    case pointerLeaves
    /// Also closes when switching apps.
    case clickOutside
    case manual

    var id: Self { self }

    var title: String {
        switch self {
        case .pointerLeaves: "When the pointer leaves"
        case .clickOutside: "When I click outside"
        case .manual: "Only with the close button or a swipe up"
        }
    }
}

/// The open nook's background. The closed notch is always solid black so it blends with the camera housing.
enum NookBackgroundStyle: String, CaseIterable, Identifiable {
    case solid
    case translucent
    case liquidGlass

    var id: Self { self }

    var title: String {
        switch self {
        case .solid: "Solid"
        case .translucent: "Translucent"
        case .liquidGlass: "Liquid Glass"
        }
    }
}

@Observable
final class GeneralSettings {
    static let contentPaddingRange = 0...24
    static let notchFineTuneWidthRange = -40...40
    static let notchFineTuneHeightRange = -10...10
    static let handlerWidthRange = 80...400
    static let handlerHeightRange = 4...24

    private enum Keys {
        static let showInFullscreen = SettingKey(name: "general.showInFullscreen", defaultValue: FullscreenVisibility.notchedScreens)
        static let mediaPlayers = SettingKey(
            name: "general.mediaPlayers",
            defaultValue: Set<MediaPlayerGroup>([.spotify, .appleMusic])
        )
        static let preferRoundButtons = SettingKey(name: "general.preferRoundButtons", defaultValue: true)
        static let nookBackground = SettingKey(name: "general.nookBackground", defaultValue: NookBackgroundStyle.liquidGlass)
        /// Replaced by `nookBackground`; read once so an earlier choice carries over.
        static let legacyTranslucentBackground = SettingKey(name: "general.translucentBackground", defaultValue: false)
        static let alwaysOpenOnHover = SettingKey(name: "general.alwaysOpenOnHover", defaultValue: false)
        static let disableHaptics = SettingKey(name: "general.disableHaptics", defaultValue: true)
        static let nookCloseBehavior = SettingKey(name: "general.nookCloseBehavior", defaultValue: NookCloseBehavior.pointerLeaves)
        static let lockWhileTyping = SettingKey(name: "general.lockWhileTyping", defaultValue: false)
        static let contentPadding = SettingKey(name: "general.contentPadding", defaultValue: 12)
        static let notchFineTuneWidth = SettingKey(name: "general.notchFineTuneWidth", defaultValue: 0)
        static let notchFineTuneHeight = SettingKey(name: "general.notchFineTuneHeight", defaultValue: 0)
        static let handlerEnabled = SettingKey(name: "general.handlerEnabled", defaultValue: false)
        static let handlerWidth = SettingKey(name: "general.handlerWidth", defaultValue: 184)
        static let handlerHeight = SettingKey(name: "general.handlerHeight", defaultValue: 8)
        static let handlerTransparent = SettingKey(name: "general.handlerTransparent", defaultValue: false)
        static let demoMode = SettingKey(name: "general.demoMode", defaultValue: false)
        static let hasAppliedLaunchAtLoginDefault = SettingKey(
            name: "general.hasAppliedLaunchAtLoginDefault",
            defaultValue: false
        )
    }

    @ObservationIgnored private let defaults: UserDefaults

    var showInFullscreen: FullscreenVisibility {
        didSet { defaults.set(showInFullscreen, for: Keys.showInFullscreen) }
    }
    /// Browsers are off by default: they are the one source that has to be polled.
    var mediaPlayers: Set<MediaPlayerGroup> {
        didSet { defaults.setEncoded(mediaPlayers, for: Keys.mediaPlayers) }
    }
    var preferRoundButtons: Bool {
        didSet { defaults.set(preferRoundButtons, for: Keys.preferRoundButtons) }
    }
    var nookBackground: NookBackgroundStyle {
        didSet { defaults.set(nookBackground, for: Keys.nookBackground) }
    }
    var alwaysOpenOnHover: Bool {
        didSet { defaults.set(alwaysOpenOnHover, for: Keys.alwaysOpenOnHover) }
    }
    var disableHaptics: Bool {
        didSet { defaults.set(disableHaptics, for: Keys.disableHaptics) }
    }
    var nookCloseBehavior: NookCloseBehavior {
        didSet { defaults.set(nookCloseBehavior, for: Keys.nookCloseBehavior) }
    }
    var lockWhileTyping: Bool {
        didSet { defaults.set(lockWhileTyping, for: Keys.lockWhileTyping) }
    }
    var contentPadding: Int {
        didSet { defaults.set(contentPadding, for: Keys.contentPadding) }
    }
    var notchFineTuneWidth: Int {
        didSet { defaults.set(notchFineTuneWidth, for: Keys.notchFineTuneWidth) }
    }
    var notchFineTuneHeight: Int {
        didSet { defaults.set(notchFineTuneHeight, for: Keys.notchFineTuneHeight) }
    }
    var handlerEnabled: Bool {
        didSet { defaults.set(handlerEnabled, for: Keys.handlerEnabled) }
    }
    var handlerWidth: Int {
        didSet { defaults.set(handlerWidth, for: Keys.handlerWidth) }
    }
    var handlerHeight: Int {
        didSet { defaults.set(handlerHeight, for: Keys.handlerHeight) }
    }
    var handlerTransparent: Bool {
        didSet { defaults.set(handlerTransparent, for: Keys.handlerTransparent) }
    }
    var demoMode: Bool {
        didSet { defaults.set(demoMode, for: Keys.demoMode) }
    }

    /// Not user-facing: records that the "launch at login = true" default was applied once,
    /// so a user who later turns it off is never re-registered. Survives "Reset Settings".
    var hasAppliedLaunchAtLoginDefault: Bool {
        didSet { defaults.set(hasAppliedLaunchAtLoginDefault, for: Keys.hasAppliedLaunchAtLoginDefault) }
    }

    var notchFineTune: CGSize {
        CGSize(width: notchFineTuneWidth, height: notchFineTuneHeight)
    }

    var handlerSize: CGSize {
        CGSize(width: handlerWidth, height: handlerHeight)
    }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        showInFullscreen = defaults.value(for: Keys.showInFullscreen)
        mediaPlayers = defaults.decodedValue(for: Keys.mediaPlayers)
        preferRoundButtons = defaults.value(for: Keys.preferRoundButtons)
        nookBackground = defaults.string(forKey: Keys.nookBackground.name) == nil
            && defaults.value(for: Keys.legacyTranslucentBackground) ? .translucent : defaults.value(for: Keys.nookBackground)
        alwaysOpenOnHover = defaults.value(for: Keys.alwaysOpenOnHover)
        disableHaptics = defaults.value(for: Keys.disableHaptics)
        nookCloseBehavior = defaults.value(for: Keys.nookCloseBehavior)
        lockWhileTyping = defaults.value(for: Keys.lockWhileTyping)
        contentPadding = defaults.value(for: Keys.contentPadding)
        notchFineTuneWidth = defaults.value(for: Keys.notchFineTuneWidth)
        notchFineTuneHeight = defaults.value(for: Keys.notchFineTuneHeight)
        handlerEnabled = defaults.value(for: Keys.handlerEnabled)
        handlerWidth = defaults.value(for: Keys.handlerWidth)
        handlerHeight = defaults.value(for: Keys.handlerHeight)
        handlerTransparent = defaults.value(for: Keys.handlerTransparent)
        demoMode = defaults.value(for: Keys.demoMode)
        hasAppliedLaunchAtLoginDefault = defaults.value(for: Keys.hasAppliedLaunchAtLoginDefault)
    }

    func resetToDefaults() {
        showInFullscreen = Keys.showInFullscreen.defaultValue
        mediaPlayers = Keys.mediaPlayers.defaultValue
        preferRoundButtons = Keys.preferRoundButtons.defaultValue
        nookBackground = Keys.nookBackground.defaultValue
        alwaysOpenOnHover = Keys.alwaysOpenOnHover.defaultValue
        disableHaptics = Keys.disableHaptics.defaultValue
        nookCloseBehavior = Keys.nookCloseBehavior.defaultValue
        lockWhileTyping = Keys.lockWhileTyping.defaultValue
        contentPadding = Keys.contentPadding.defaultValue
        notchFineTuneWidth = Keys.notchFineTuneWidth.defaultValue
        notchFineTuneHeight = Keys.notchFineTuneHeight.defaultValue
        handlerEnabled = Keys.handlerEnabled.defaultValue
        handlerWidth = Keys.handlerWidth.defaultValue
        handlerHeight = Keys.handlerHeight.defaultValue
        handlerTransparent = Keys.handlerTransparent.defaultValue
        demoMode = Keys.demoMode.defaultValue
    }
}
