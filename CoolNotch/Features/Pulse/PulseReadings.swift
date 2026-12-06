import Foundation

/// One raw reading of the system counters, stamped with the uptime clock so a wall-clock change
/// cannot bend a rate.
nonisolated struct PulseSample: Equatable, Sendable {
    var uptime: TimeInterval
    var cpu: CPUTickCounters
    /// Nil while the memory row is hidden: nothing is read for a row nobody sees.
    var memory: MemoryPageCounters?
    /// Nil while the network row is hidden.
    var network: [String: InterfaceByteCounters]?
    var thermal: ThermalLevel
}

/// What the Pulse widget shows, built up one sample at a time. Rates stay nil until two samples exist,
/// which is what the widget's "measuring..." state hangs on.
nonisolated struct PulseReadings: Equatable, Sendable {
    /// Forty seconds of history at the default 2 s interval: one point every 3 pt across a stat card.
    static let historyCapacity = 20

    private(set) var cpuLoad: Double?
    /// Oldest first, at most `historyCapacity` values.
    private(set) var cpuHistory: [Double] = []
    /// How many loads have been measured since sampling began. It keeps counting after the history is
    /// full, which is how the chart knows a new point arrived and scrolls by one step.
    private(set) var cpuSampleCount = 0
    private(set) var memory: MemoryUsage?
    private(set) var network: NetworkRate?
    private(set) var thermal: ThermalLevel?

    private var baseline: PulseSample?

    mutating func consume(_ sample: PulseSample) {
        defer { baseline = sample }
        thermal = sample.thermal
        memory = sample.memory.map(PulseMath.memoryUsage)
        guard let baseline else { return }
        cpuLoad = PulseMath.cpuLoad(from: baseline.cpu, to: sample.cpu)
        if let cpuLoad {
            cpuHistory.append(cpuLoad)
            cpuSampleCount += 1
            cpuHistory.removeFirst(max(cpuHistory.count - Self.historyCapacity, 0))
        }
        network = networkRate(from: baseline, to: sample)
    }

    private func networkRate(from baseline: PulseSample, to sample: PulseSample) -> NetworkRate? {
        guard let earlier = baseline.network, let later = sample.network else { return nil }
        return PulseMath.networkRate(from: earlier, to: later, elapsed: sample.uptime - baseline.uptime)
    }
}

/// Decides whether a thermal change is worth the notch glow.
nonisolated enum ThermalGlowRule {
    /// Glows once per climb into serious or critical. Cooling down stays quiet, and so does fair:
    /// a warm Mac is normal under load.
    static func shouldGlow(from previous: ThermalLevel, to current: ThermalLevel) -> Bool {
        current >= .serious && current > previous
    }
}

nonisolated extension ThermalLevel {
    var needsAttention: Bool { self >= .serious }

    var label: String {
        switch self {
        case .nominal: "Cool"
        case .fair: "Warm"
        case .serious: "Hot"
        case .critical: "Too hot"
        }
    }
}

nonisolated extension MemoryPressureLevel {
    var needsAttention: Bool { self == .critical }
}

extension PowerSourceSnapshot {
    /// The same threshold the Battery live activity warns at, so the two never disagree.
    var isRunningLow: Bool {
        !isOnACPower && level <= BatteryEventDetector.lowBatteryLevel
    }
}
