import Foundation
import Observation

/// The readings beside CPU that the user can hide.
enum PulseRow: String, CaseIterable, Identifiable {
    case memory
    case network
    case battery

    var id: Self { self }
}

/// How the monitor should sample while the widget is on screen: how often, and for which rows.
struct PulseSamplingPlan: Equatable {
    var interval: TimeInterval
    var rows: Set<PulseRow>
}

/// How Pulse samples, which readings it shows, and whether heat makes the notch glow.
@Observable
final class PulseSettings {
    /// Seconds between samples. Below 1 s the widget would cost more than it tells; above 5 s it feels stuck.
    static let sampleIntervalRange = 1...5

    private enum Keys {
        static let sampleInterval = SettingKey(name: "pulse.sampleInterval", defaultValue: 2)
        static let showsMemory = SettingKey(name: "pulse.showsMemory", defaultValue: true)
        static let showsNetwork = SettingKey(name: "pulse.showsNetwork", defaultValue: true)
        static let showsBattery = SettingKey(name: "pulse.showsBattery", defaultValue: true)
        static let glowsWhenHot = SettingKey(name: "pulse.glowsWhenHot", defaultValue: true)
    }

    @ObservationIgnored private let defaults: UserDefaults

    var sampleInterval: Int {
        didSet { defaults.set(sampleInterval, for: Keys.sampleInterval) }
    }
    var showsMemory: Bool {
        didSet { defaults.set(showsMemory, for: Keys.showsMemory) }
    }
    var showsNetwork: Bool {
        didSet { defaults.set(showsNetwork, for: Keys.showsNetwork) }
    }
    var showsBattery: Bool {
        didSet { defaults.set(showsBattery, for: Keys.showsBattery) }
    }
    /// The notch glows when the Mac's thermal state climbs to serious or critical. Off by default because
    /// the glow arrives without words, and only makes sense to someone who asked for it.
    var glowsWhenHot: Bool {
        didSet { defaults.set(glowsWhenHot, for: Keys.glowsWhenHot) }
    }

    var shownRows: Set<PulseRow> {
        var rows: Set<PulseRow> = []
        if showsMemory { rows.insert(.memory) }
        if showsNetwork { rows.insert(.network) }
        if showsBattery { rows.insert(.battery) }
        return rows
    }

    var samplingPlan: PulseSamplingPlan {
        PulseSamplingPlan(interval: TimeInterval(sampleInterval), rows: shownRows)
    }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        // The stored value is clamped because a 0 s interval from a hand-edited plist would spin the timer.
        let range = Self.sampleIntervalRange
        sampleInterval = min(max(defaults.value(for: Keys.sampleInterval), range.lowerBound), range.upperBound)
        showsMemory = defaults.value(for: Keys.showsMemory)
        showsNetwork = defaults.value(for: Keys.showsNetwork)
        showsBattery = defaults.value(for: Keys.showsBattery)
        glowsWhenHot = defaults.value(for: Keys.glowsWhenHot)
    }

    func resetToDefaults() {
        sampleInterval = Keys.sampleInterval.defaultValue
        showsMemory = Keys.showsMemory.defaultValue
        showsNetwork = Keys.showsNetwork.defaultValue
        showsBattery = Keys.showsBattery.defaultValue
        glowsWhenHot = Keys.glowsWhenHot.defaultValue
    }
}
