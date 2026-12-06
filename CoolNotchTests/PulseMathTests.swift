import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct PulseMathTests {
    private func ticks(user: UInt32 = 0, system: UInt32 = 0, idle: UInt32 = 0, nice: UInt32 = 0) -> CPUTickCounters {
        CPUTickCounters(user: user, system: system, idle: idle, nice: nice)
    }

    private func interface(received: UInt32, sent: UInt32) -> InterfaceByteCounters {
        InterfaceByteCounters(received: received, sent: sent)
    }

    // MARK: CPU

    @Test func cpuLoadIsBusyShareOfElapsedTicks() {
        let earlier = ticks(user: 1000, system: 500, idle: 8000, nice: 10)
        let later = ticks(user: 1200, system: 600, idle: 8650, nice: 60)

        // 200 user + 100 system + 50 nice busy, 650 idle.
        #expect(PulseMath.cpuLoad(from: earlier, to: later) == 0.35)
    }

    @Test func cpuLoadIsNilWhenNoTickElapsed() {
        let reading = ticks(user: 10, system: 10, idle: 10)

        #expect(PulseMath.cpuLoad(from: reading, to: reading) == nil)
    }

    @Test func cpuLoadSurvivesACounterRollover() {
        let earlier = ticks(user: UInt32.max - 49, system: 0, idle: UInt32.max - 149)
        let later = ticks(user: 50, system: 0, idle: 150)

        // User advanced 100 ticks and idle 300, each across the 32-bit boundary.
        #expect(PulseMath.cpuLoad(from: earlier, to: later) == 0.25)
    }

    @Test func fullyBusyAndFullyIdleAreTheBounds() {
        #expect(PulseMath.cpuLoad(from: ticks(), to: ticks(user: 400)) == 1)
        #expect(PulseMath.cpuLoad(from: ticks(), to: ticks(idle: 400)) == 0)
    }

    // MARK: Byte counters

    @Test func counterAdvanceIsThePlainDifference() {
        #expect(PulseMath.counterAdvance(from: 1000, to: 4000) == 3000)
        #expect(PulseMath.counterAdvance(from: 7, to: 7) == 0)
    }

    @Test func counterAdvanceCountsAcrossARollover() {
        #expect(PulseMath.counterAdvance(from: UInt32.max - 99, to: 400) == 500)
    }

    @Test func counterResetCountsAsNothing() {
        // The interface was re-created: its counter restarted near zero from a low value, which read as a
        // rollover would be almost 4 GB in one interval.
        #expect(PulseMath.counterAdvance(from: 5_000_000, to: 1200) == 0)
    }

    @Test func largeForwardAdvanceIsNotMistakenForAReset() {
        #expect(PulseMath.counterAdvance(from: 0, to: 3_000_000_000) == 3_000_000_000)
    }

    // MARK: Network rate

    @Test func networkRateDividesByteAdvanceByElapsedTime() {
        let earlier = ["en0": interface(received: 1000, sent: 500)]
        let later = ["en0": interface(received: 5000, sent: 1500)]

        let rate = PulseMath.networkRate(from: earlier, to: later, elapsed: 2)

        #expect(rate == NetworkRate(receivedBytesPerSecond: 2000, sentBytesPerSecond: 500))
    }

    @Test func networkRateSumsInterfaces() {
        let earlier = ["en0": interface(received: 0, sent: 0), "en5": interface(received: 100, sent: 100)]
        let later = ["en0": interface(received: 300, sent: 30), "en5": interface(received: 200, sent: 170)]

        let rate = PulseMath.networkRate(from: earlier, to: later, elapsed: 1)

        #expect(rate == NetworkRate(receivedBytesPerSecond: 400, sentBytesPerSecond: 100))
    }

    @Test func networkRateIsNilWithoutElapsedTime() {
        let counters = ["en0": interface(received: 10, sent: 10)]

        #expect(PulseMath.networkRate(from: counters, to: counters, elapsed: 0) == nil)
        #expect(PulseMath.networkRate(from: counters, to: counters, elapsed: -1.5) == nil)
    }

    @Test func interfaceWithoutABaselineIsLeftOut() {
        let earlier = ["en0": interface(received: 100, sent: 100)]
        let later = [
            "en0": interface(received: 600, sent: 100),
            "utun4": interface(received: 9_000_000, sent: 9_000_000)
        ]

        let rate = PulseMath.networkRate(from: earlier, to: later, elapsed: 1)

        #expect(rate == NetworkRate(receivedBytesPerSecond: 500, sentBytesPerSecond: 0))
    }

    @Test func interfaceThatWentAwayIsLeftOut() {
        let earlier = ["en0": interface(received: 100, sent: 100), "utun4": interface(received: 50, sent: 50)]
        let later = ["en0": interface(received: 300, sent: 200)]

        let rate = PulseMath.networkRate(from: earlier, to: later, elapsed: 1)

        #expect(rate == NetworkRate(receivedBytesPerSecond: 200, sentBytesPerSecond: 100))
    }

    @Test func networkRateCountsAcrossARollover() {
        let earlier = ["en0": interface(received: UInt32.max - 999, sent: 0)]
        let later = ["en0": interface(received: 3000, sent: 0)]

        let rate = PulseMath.networkRate(from: earlier, to: later, elapsed: 2)

        #expect(rate?.receivedBytesPerSecond == 2000)
    }

    // MARK: Memory

    @Test func memoryUsedIsAppPlusWiredPlusCompressed() {
        let counters = MemoryPageCounters(
            anonymousPages: 500, purgeablePages: 100, wiredPages: 200, compressorPages: 300,
            pageSize: 16_384, physicalBytes: 16 * 1_073_741_824
        )

        let usage = PulseMath.memoryUsage(counters)

        #expect(usage.usedBytes == 900 * 16_384)
        #expect(usage.totalBytes == 16 * 1_073_741_824)
    }

    @Test func memoryUsedNeverUnderflowsOrExceedsPhysical() {
        let inconsistent = MemoryPageCounters(
            anonymousPages: 10, purgeablePages: 40, wiredPages: 5, compressorPages: 5,
            pageSize: 4096, physicalBytes: 8192
        )

        let usage = PulseMath.memoryUsage(inconsistent)

        #expect(usage.usedBytes == 8192)
    }

    @Test func memoryShareIsUsedOverTotalAndZeroWithoutATotal() {
        #expect(MemoryUsage(usedBytes: 4, totalBytes: 16).usedShare == 0.25)
        #expect(MemoryUsage(usedBytes: 20, totalBytes: 16).usedShare == 1)
        #expect(MemoryUsage(usedBytes: 4, totalBytes: 0).usedShare == 0)
    }
}
