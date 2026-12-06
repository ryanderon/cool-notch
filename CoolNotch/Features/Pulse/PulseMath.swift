import Foundation

nonisolated struct MemoryUsage: Equatable, Sendable {
    var usedBytes: UInt64
    var totalBytes: UInt64

    /// 0...1, for the memory card's level. Zero when the total is unknown.
    var usedShare: Double {
        totalBytes > 0 ? min(Double(usedBytes) / Double(totalBytes), 1) : 0
    }
}

nonisolated struct NetworkRate: Equatable, Sendable {
    var receivedBytesPerSecond: Double
    var sentBytesPerSecond: Double
}

/// Turns two raw counter readings into the numbers the widget shows. Every function returns nil instead of
/// a number when the two readings cannot support one, so the widget never shows a made-up value.
nonisolated enum PulseMath {
    /// Share of CPU time spent working between two readings, 0...1 across all cores.
    /// Nil when no tick elapsed between them (the same reading twice).
    static func cpuLoad(from earlier: CPUTickCounters, to later: CPUTickCounters) -> Double? {
        // Wrapping subtraction gives the true tick count even when a 32-bit counter rolled over in between.
        let busy = UInt64(later.user &- earlier.user) + UInt64(later.system &- earlier.system)
            + UInt64(later.nice &- earlier.nice)
        let total = busy + UInt64(later.idle &- earlier.idle)
        guard total > 0 else { return nil }
        return Double(busy) / Double(total)
    }

    /// How far a 32-bit byte counter moved. A counter that went backwards either rolled over (the wrapped
    /// difference is the true amount) or was reset because its interface was re-created. A reset looks like
    /// a rollover of more than half the counter's range, and counts as nothing rather than as gigabytes.
    static func counterAdvance(from earlier: UInt32, to later: UInt32) -> UInt32 {
        if later >= earlier {
            return later - earlier
        }
        let wrapped = later &- earlier
        return wrapped > UInt32.max / 2 ? 0 : wrapped
    }

    /// Throughput summed over the interfaces present in both readings. An interface that appeared in between
    /// (a VPN connecting) has no baseline yet and joins from the next reading on.
    /// Nil when no time passed, or the clock went backwards.
    static func networkRate(
        from earlier: [String: InterfaceByteCounters],
        to later: [String: InterfaceByteCounters],
        elapsed: TimeInterval
    ) -> NetworkRate? {
        guard elapsed > 0 else { return nil }
        var received: UInt64 = 0
        var sent: UInt64 = 0
        for (name, counters) in later {
            guard let baseline = earlier[name] else { continue }
            received += UInt64(counterAdvance(from: baseline.received, to: counters.received))
            sent += UInt64(counterAdvance(from: baseline.sent, to: counters.sent))
        }
        return NetworkRate(
            receivedBytesPerSecond: Double(received) / elapsed,
            sentBytesPerSecond: Double(sent) / elapsed
        )
    }

    /// "Memory Used" the way Activity Monitor counts it: app memory (anonymous minus purgeable) plus wired
    /// plus compressed. File cache is left out because the system gives it back on demand.
    static func memoryUsage(_ counters: MemoryPageCounters) -> MemoryUsage {
        // The two counters are separate kernel globals, not one consistent snapshot, and unsigned
        // subtraction traps on underflow.
        let appPages = counters.anonymousPages > counters.purgeablePages
            ? counters.anonymousPages - counters.purgeablePages
            : 0
        let usedBytes = (appPages + counters.wiredPages + counters.compressorPages) * counters.pageSize
        return MemoryUsage(usedBytes: min(usedBytes, counters.physicalBytes), totalBytes: counters.physicalBytes)
    }
}
