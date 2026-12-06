import Foundation
import Observation

/// What a countdown is for. Each mode remembers its own length.
enum TimerMode: String, CaseIterable, Identifiable {
    case focus
    case rest = "break"

    var id: Self { self }

    var title: String {
        switch self {
        case .focus: "Focus"
        case .rest: "Break"
        }
    }
}

/// The choices the Timer widget remembers between launches: the mode, the last length used for each mode,
/// and whether the end of a countdown makes a sound.
@Observable
final class TimerPreferences {
    static let minuteRange = 1...180

    private enum Keys {
        static let mode = SettingKey(name: "nook.timer.mode", defaultValue: TimerMode.focus)
        static let focusMinutes = SettingKey(name: "nook.timer.focusMinutes", defaultValue: 25)
        static let breakMinutes = SettingKey(name: "nook.timer.breakMinutes", defaultValue: 5)
        static let playsSound = SettingKey(name: "nook.timer.playsSound", defaultValue: true)
    }

    @ObservationIgnored private let defaults: UserDefaults

    var mode: TimerMode {
        didSet { defaults.set(mode, for: Keys.mode) }
    }
    var playsSound: Bool {
        didSet { defaults.set(playsSound, for: Keys.playsSound) }
    }
    private var focusMinutes: Int {
        didSet { defaults.set(focusMinutes, for: Keys.focusMinutes) }
    }
    private var breakMinutes: Int {
        didSet { defaults.set(breakMinutes, for: Keys.breakMinutes) }
    }

    /// The length chosen for the selected mode.
    var minutes: Int {
        get { minutes(for: mode) }
        set {
            switch mode {
            case .focus: focusMinutes = Self.clamped(newValue)
            case .rest: breakMinutes = Self.clamped(newValue)
            }
        }
    }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        mode = defaults.value(for: Keys.mode)
        playsSound = defaults.value(for: Keys.playsSound)
        // Clamped because a hand-edited plist could hold a length the dial cannot show.
        focusMinutes = Self.clamped(defaults.value(for: Keys.focusMinutes))
        breakMinutes = Self.clamped(defaults.value(for: Keys.breakMinutes))
    }

    func minutes(for mode: TimerMode) -> Int {
        switch mode {
        case .focus: focusMinutes
        case .rest: breakMinutes
        }
    }

    private static func clamped(_ minutes: Int) -> Int {
        min(max(minutes, minuteRange.lowerBound), minuteRange.upperBound)
    }
}
