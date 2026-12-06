import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct PulseFormatTests {
    private let english = Locale(identifier: "en_US")
    private let gigabyte: UInt64 = 1_073_741_824

    private func rate(_ bytesPerSecond: Double) -> String {
        PulseFormat.byteRate(bytesPerSecond, locale: english)
    }

    // MARK: Byte rate

    @Test func bytesHaveNoDecimals() {
        #expect(rate(0) == "0 B/s")
        #expect(rate(512.4) == "512 B/s")
        #expect(rate(999) == "999 B/s")
    }

    @Test func smallValuesOfAUnitKeepOneDecimal() {
        #expect(rate(1000) == "1.0 KB/s")
        #expect(rate(1_240_000) == "1.2 MB/s")
        #expect(rate(9_940_000) == "9.9 MB/s")
        #expect(rate(2_500_000_000) == "2.5 GB/s")
    }

    @Test func tenAndAboveDropTheDecimal() {
        #expect(rate(9_960_000) == "10 MB/s")
        #expect(rate(48_300_000) == "48 MB/s")
        #expect(rate(30_400) == "30 KB/s")
        #expect(rate(999_400) == "999 KB/s")
    }

    @Test func valuesThatWouldRoundToAThousandMoveUpAUnit() {
        #expect(rate(999.6) == "1.0 KB/s")
        #expect(rate(999_600) == "1.0 MB/s")
        #expect(rate(999_950_000) == "1.0 GB/s")
    }

    @Test func gigabytesAreTheLargestUnit() {
        #expect(rate(1_250_000_000_000) == "1250 GB/s")
    }

    @Test func negativeRateReadsAsZero() {
        #expect(rate(-40) == "0 B/s")
    }

    @Test func byteRateUsesTheLocaleDecimalSeparator() {
        #expect(PulseFormat.byteRate(1_240_000, locale: Locale(identifier: "id_ID")) == "1,2 MB/s")
    }

    // MARK: Percent

    @Test func percentRoundsToWholeNumbers() {
        #expect(PulseFormat.percent(0) == "0%")
        #expect(PulseFormat.percent(0.374) == "37%")
        #expect(PulseFormat.percent(0.375) == "38%")
        #expect(PulseFormat.percent(1) == "100%")
    }

    @Test func percentStaysWithinZeroAndAHundred() {
        #expect(PulseFormat.percent(-0.2) == "0%")
        #expect(PulseFormat.percent(1.3) == "100%")
    }

    // MARK: Memory

    @Test func memoryShowsUsedOverTotalInGigabytes() {
        let usage = MemoryUsage(usedBytes: 12_025_908_429, totalBytes: 16 * gigabyte)

        #expect(PulseFormat.memory(usage, locale: english) == "11.2 / 16 GB")
    }

    @Test func memoryKeepsADecimalForAFractionalTotal() {
        let usage = MemoryUsage(usedBytes: 3 * gigabyte, totalBytes: 7 * gigabyte + gigabyte / 2)

        #expect(PulseFormat.memory(usage, locale: english) == "3.0 / 7.5 GB")
    }

    // MARK: Battery

    @Test func batteryNamesItsPowerState() {
        let charging = PowerSourceSnapshot(level: 82, isCharging: true, isOnACPower: true)
        let held = PowerSourceSnapshot(level: 80, isCharging: false, isOnACPower: true)
        let discharging = PowerSourceSnapshot(level: 41, isCharging: false, isOnACPower: false)

        #expect(PulseFormat.battery(charging) == "82% charging")
        #expect(PulseFormat.battery(held) == "80% plugged in")
        #expect(PulseFormat.battery(discharging) == "41%")
    }

    @Test func batteryIsLowOnlyWhileDischarging() {
        #expect(PowerSourceSnapshot(level: 20, isCharging: false, isOnACPower: false).isRunningLow)
        #expect(!PowerSourceSnapshot(level: 21, isCharging: false, isOnACPower: false).isRunningLow)
        #expect(!PowerSourceSnapshot(level: 5, isCharging: true, isOnACPower: true).isRunningLow)
    }
}
