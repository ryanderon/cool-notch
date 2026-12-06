import Foundation
import Observation

/// How the teleprompter reads: pace, text size, and the reading aids.
@Observable
final class TeleprompterSettings {
    static let fontSizeRange = 13...26

    private enum Keys {
        static let wordsPerMinute = SettingKey(
            name: "teleprompter.wordsPerMinute", defaultValue: TeleprompterPace.standard
        )
        static let fontSize = SettingKey(name: "teleprompter.fontSize", defaultValue: 17)
        static let isMirrored = SettingKey(name: "teleprompter.mirrored", defaultValue: false)
        static let startsWithCountdown = SettingKey(name: "teleprompter.startsWithCountdown", defaultValue: true)
        static let pausesOnHover = SettingKey(name: "teleprompter.pausesOnHover", defaultValue: true)
    }

    @ObservationIgnored private let defaults: UserDefaults

    /// Reading speed in words per minute, within `TeleprompterPace.range`.
    var wordsPerMinute: Int {
        didSet { defaults.set(wordsPerMinute, for: Keys.wordsPerMinute) }
    }
    /// Point size of the script text.
    var fontSize: Int {
        didSet { defaults.set(fontSize, for: Keys.fontSize) }
    }
    /// Flips the text horizontally for beam-splitter rigs, where it is read off a mirror.
    var isMirrored: Bool {
        didSet { defaults.set(isMirrored, for: Keys.isMirrored) }
    }
    /// Counts 3, 2, 1 before the script starts from the top.
    var startsWithCountdown: Bool {
        didSet { defaults.set(startsWithCountdown, for: Keys.startsWithCountdown) }
    }
    /// Holds the script still while the pointer is over the text.
    var pausesOnHover: Bool {
        didSet { defaults.set(pausesOnHover, for: Keys.pausesOnHover) }
    }

    var countdownLength: Int {
        startsWithCountdown ? TeleprompterPhase.countdownLength : 0
    }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        wordsPerMinute = TeleprompterPace.clamped(defaults.value(for: Keys.wordsPerMinute))
        let storedFontSize = defaults.value(for: Keys.fontSize)
        fontSize = min(max(storedFontSize, Self.fontSizeRange.lowerBound), Self.fontSizeRange.upperBound)
        isMirrored = defaults.value(for: Keys.isMirrored)
        startsWithCountdown = defaults.value(for: Keys.startsWithCountdown)
        pausesOnHover = defaults.value(for: Keys.pausesOnHover)
    }

    func resetToDefaults() {
        wordsPerMinute = Keys.wordsPerMinute.defaultValue
        fontSize = Keys.fontSize.defaultValue
        isMirrored = Keys.isMirrored.defaultValue
        startsWithCountdown = Keys.startsWithCountdown.defaultValue
        pausesOnHover = Keys.pausesOnHover.defaultValue
    }
}
