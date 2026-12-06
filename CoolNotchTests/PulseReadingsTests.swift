import CoreGraphics
import Dispatch
import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct PulseReadingsTests {
    /// A sample `seconds` after boot on a Mac that is busy for `busyShare` of every second.
    private func sample(at seconds: Double, busyShare: Double = 0.5, receivedBytes: UInt32? = nil) -> PulseSample {
        let busyTicks = UInt32(seconds * 100 * busyShare)
        return PulseSample(
            uptime: seconds,
            cpu: CPUTickCounters(user: busyTicks, system: 0, idle: UInt32(seconds * 100) - busyTicks, nice: 0),
            memory: MemoryPageCounters(
                anonymousPages: 100, purgeablePages: 0, wiredPages: 0, compressorPages: 0,
                pageSize: 4096, physicalBytes: 4_096_000
            ),
            network: receivedBytes.map { ["en0": InterfaceByteCounters(received: $0, sent: 0)] },
            thermal: .nominal
        )
    }

    // MARK: Folding samples

    @Test func firstSampleGivesNoRates() {
        var readings = PulseReadings()

        readings.consume(sample(at: 10, receivedBytes: 1000))

        #expect(readings.cpuLoad == nil)
        #expect(readings.network == nil)
        #expect(readings.cpuHistory.isEmpty)
    }

    @Test func firstSampleAlreadyGivesInstantReadings() {
        var readings = PulseReadings()

        readings.consume(sample(at: 10))

        #expect(readings.memory == MemoryUsage(usedBytes: 409_600, totalBytes: 4_096_000))
        #expect(readings.thermal == .nominal)
    }

    @Test func secondSampleGivesRates() {
        var readings = PulseReadings()
        readings.consume(sample(at: 10, receivedBytes: 1000))

        readings.consume(sample(at: 12, receivedBytes: 5000))

        #expect(readings.cpuLoad == 0.5)
        #expect(readings.cpuHistory == [0.5])
        #expect(readings.network?.receivedBytesPerSecond == 2000)
    }

    @Test func networkStaysUnknownWhileItsRowIsHidden() {
        var readings = PulseReadings()
        readings.consume(sample(at: 10))

        readings.consume(sample(at: 12))

        #expect(readings.cpuLoad == 0.5)
        #expect(readings.network == nil)
    }

    @Test func historyKeepsOnlyTheNewestValues() {
        var readings = PulseReadings()

        for second in 1...(PulseReadings.historyCapacity + 6) {
            readings.consume(sample(at: Double(second)))
        }

        #expect(readings.cpuHistory.count == PulseReadings.historyCapacity)
    }

    @Test func sampleCountKeepsCountingAfterTheHistoryIsFull() {
        var readings = PulseReadings()

        for second in 1...(PulseReadings.historyCapacity + 6) {
            readings.consume(sample(at: Double(second)))
        }

        // The first sample is only a baseline, so it measures no load.
        #expect(readings.cpuSampleCount == PulseReadings.historyCapacity + 5)
    }

    @Test func aRepeatedSampleLeavesTheHistoryAlone() {
        var readings = PulseReadings()
        readings.consume(sample(at: 10))
        readings.consume(sample(at: 12))

        readings.consume(sample(at: 12))

        #expect(readings.cpuLoad == nil)
        #expect(readings.cpuHistory == [0.5])
    }

    // MARK: Thermal

    @Test func glowOnlyWhenHeatClimbsIntoSeriousOrCritical() {
        #expect(ThermalGlowRule.shouldGlow(from: .nominal, to: .serious))
        #expect(ThermalGlowRule.shouldGlow(from: .fair, to: .critical))
        #expect(ThermalGlowRule.shouldGlow(from: .serious, to: .critical))
    }

    @Test func noGlowForWarmCoolingOrUnchangedStates() {
        #expect(!ThermalGlowRule.shouldGlow(from: .nominal, to: .fair))
        #expect(!ThermalGlowRule.shouldGlow(from: .critical, to: .serious))
        #expect(!ThermalGlowRule.shouldGlow(from: .serious, to: .nominal))
        #expect(!ThermalGlowRule.shouldGlow(from: .serious, to: .serious))
    }

    @Test func thermalLevelsMirrorTheSystemStates() {
        #expect(ThermalLevel(.nominal) == .nominal)
        #expect(ThermalLevel(.fair) == .fair)
        #expect(ThermalLevel(.serious) == .serious)
        #expect(ThermalLevel(.critical) == .critical)
        #expect(ThermalLevel.fair < ThermalLevel.serious)
    }

    @Test func onlySeriousAndCriticalHeatNeedAttention() {
        #expect(!ThermalLevel.nominal.needsAttention)
        #expect(!ThermalLevel.fair.needsAttention)
        #expect(ThermalLevel.serious.needsAttention)
        #expect(ThermalLevel.critical.needsAttention)
    }

    // MARK: Memory pressure

    @Test func memoryPressureTakesTheMostSevereFlag() {
        #expect(MemoryPressureLevel(.normal) == .normal)
        #expect(MemoryPressureLevel(.warning) == .warning)
        #expect(MemoryPressureLevel([.warning, .critical]) == .critical)
        #expect(MemoryPressureLevel([]) == .normal)
    }

    @Test func onlyCriticalMemoryPressureNeedsAttention() {
        #expect(!MemoryPressureLevel.normal.needsAttention)
        #expect(!MemoryPressureLevel.warning.needsAttention)
        #expect(MemoryPressureLevel.critical.needsAttention)
    }

    // MARK: Sparkline

    @Test func sparklinePinsTheNewestValueToTheRightEdge() {
        let points = PulseSparklineGeometry.points(
            for: [0, 0.5, 1], capacity: 11, in: CGSize(width: 100, height: 40)
        )

        #expect(points == [CGPoint(x: 80, y: 40), CGPoint(x: 90, y: 20), CGPoint(x: 100, y: 0)])
    }

    @Test func sparklineSpansTheWidthWhenFull() {
        let points = PulseSparklineGeometry.points(
            for: [0.2, 0.2, 0.2, 0.2, 0.2], capacity: 5, in: CGSize(width: 80, height: 10)
        )

        #expect(points.first?.x == 0)
        #expect(points.last?.x == 80)
    }

    @Test func sparklineDropsValuesBeyondItsCapacityAndClampsTheRest() {
        let points = PulseSparklineGeometry.points(
            for: [0.9, -1, 2], capacity: 2, in: CGSize(width: 10, height: 10)
        )

        #expect(points == [CGPoint(x: 0, y: 10), CGPoint(x: 10, y: 0)])
    }

    @Test func aNewSampleStartsOneStepPastTheRightEdgeAndScrollsIn() {
        let size = CGSize(width: 100, height: 40)

        let arriving = PulseSparklineGeometry.points(for: [0, 1], capacity: 11, in: size, stepsBehind: 1)
        let halfway = PulseSparklineGeometry.points(for: [0, 1], capacity: 11, in: size, stepsBehind: 0.5)

        #expect(arriving.map(\.x) == [100, 110])
        #expect(halfway.map(\.x) == [95, 105])
    }

    @Test func aResetHistoryNeverScrollsBackwards() {
        let size = CGSize(width: 100, height: 40)

        let afterReset = PulseSparklineGeometry.points(for: [0.5], capacity: 11, in: size, stepsBehind: -12)
        let farBehind = PulseSparklineGeometry.points(for: [0.5], capacity: 11, in: size, stepsBehind: 9)

        #expect(afterReset.map(\.x) == [100])
        #expect(farBehind.map(\.x) == [110])
    }

    @Test func sparklineIsEmptyWithoutValues() {
        #expect(PulseSparklineGeometry.points(for: [], capacity: 30, in: CGSize(width: 90, height: 30)).isEmpty)
    }
}

@MainActor
struct PulseSettingsTests {
    private let defaults: UserDefaults

    init() throws {
        defaults = try makeIsolatedDefaults()
    }

    @Test func defaultsSampleEveryTwoSecondsWithEveryRowAndTheGlow() {
        let pulse = PulseSettings(defaults: defaults)

        #expect(pulse.sampleInterval == 2)
        #expect(pulse.shownRows == Set(PulseRow.allCases))
        #expect(pulse.glowsWhenHot)
        #expect(pulse.samplingPlan == PulseSamplingPlan(interval: 2, rows: Set(PulseRow.allCases)))
    }

    @Test func changesPersist() {
        let pulse = PulseSettings(defaults: defaults)
        pulse.sampleInterval = 5
        pulse.showsNetwork = false
        pulse.glowsWhenHot = false

        let reloaded = PulseSettings(defaults: defaults)

        #expect(reloaded.sampleInterval == 5)
        #expect(reloaded.shownRows == [.memory, .battery])
        #expect(!reloaded.glowsWhenHot)
    }

    @Test func storedIntervalOutsideTheRangeIsClamped() {
        defaults.set(0, forKey: "pulse.sampleInterval")
        #expect(PulseSettings(defaults: defaults).sampleInterval == 1)

        defaults.set(60, forKey: "pulse.sampleInterval")
        #expect(PulseSettings(defaults: defaults).sampleInterval == 5)
    }

    @Test func resetRestoresDefaults() {
        let pulse = PulseSettings(defaults: defaults)
        pulse.sampleInterval = 4
        pulse.showsMemory = false
        pulse.glowsWhenHot = false

        pulse.resetToDefaults()

        #expect(pulse.sampleInterval == 2)
        #expect(pulse.showsMemory)
        #expect(pulse.glowsWhenHot)
    }
}
