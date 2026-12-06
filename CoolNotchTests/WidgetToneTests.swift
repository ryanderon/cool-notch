import CoreGraphics
import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct WidgetToneTests {
    private let now = Date(timeIntervalSince1970: 1_790_769_600)

    private func event(startingIn seconds: TimeInterval, isAllDay: Bool = false) -> CalendarEventItem {
        let start = now.addingTimeInterval(seconds)
        return CalendarEventItem(
            id: "event", title: "Standup", startDate: start, endDate: start.addingTimeInterval(1800),
            isAllDay: isAllDay, calendarID: "work", calendarColor: CGColor(gray: 1, alpha: 1)
        )
    }

    @Test func onlyLowBatteryAsksForAttention() {
        #expect(BatteryEvent(level: 15, isCharging: false, reason: .low).tone == .signal)
        #expect(BatteryEvent(level: 60, isCharging: false, reason: .unplugged).tone == .plain)
        #expect(BatteryEvent(level: 60, isCharging: true, reason: .pluggedIn).tone == .positive)
    }

    @Test func batteryLevelIsEnergyColoredUntilItIsTheWarning() {
        #expect(BatteryEvent(level: 60, isCharging: true, reason: .pluggedIn).levelTone == .energy)
        #expect(BatteryEvent(level: 60, isCharging: false, reason: .unplugged).levelTone == .energy)
        #expect(BatteryEvent(level: 15, isCharging: false, reason: .low).levelTone == .signal)
    }

    @Test func connectedDeviceReadsAsHealthy() {
        let connected = BluetoothDeviceEvent(deviceName: "Buds", deviceKind: .headphones, isConnected: true)

        #expect(LiveActivity.bluetooth(connected).tone == .positive)
    }

    @Test func calendarAndLowBatteryAreTheOnlySignalActivities() {
        let upcoming = UpcomingEvent(title: "Standup", startDate: now)
        let headphones = BluetoothDeviceEvent(deviceName: "Buds", deviceKind: .headphones, isConnected: true)
        let quietActivities: [LiveActivity] = [
            .media, .filesTray(itemCount: 2), .newUpdate(version: "1.2"), .timerEnded, .bluetooth(headphones),
            .battery(BatteryEvent(level: 80, isCharging: true, reason: .pluggedIn))
        ]

        #expect(LiveActivity.calendar(upcoming).tone == .signal)
        #expect(LiveActivity.battery(BatteryEvent(level: 9, isCharging: false, reason: .low)).tone == .signal)
        #expect(quietActivities.allSatisfy { $0.tone != .signal })
    }

    @Test func disconnectedDeviceGoesQuiet() {
        let gone = BluetoothDeviceEvent(deviceName: "Buds", deviceKind: .headphones, isConnected: false)

        #expect(LiveActivity.bluetooth(gone).tone == .quiet)
    }

    @Test func eventIsSoonOnlyInsideTheReminderWindow() {
        #expect(CalendarEventRules.isStartingSoon(event(startingIn: 120), now: now))
        #expect(CalendarEventRules.isStartingSoon(event(startingIn: CalendarEventRules.reminderLeadTime), now: now))
        #expect(!CalendarEventRules.isStartingSoon(event(startingIn: 3600), now: now))
        #expect(!CalendarEventRules.isStartingSoon(event(startingIn: -60), now: now))
        #expect(!CalendarEventRules.isStartingSoon(event(startingIn: 120, isAllDay: true), now: now))
    }

    @Test func emptyCalendarMessageNamesTheRange() {
        #expect(CalendarEventRules.emptyMessage(daysAhead: 0) == "Nothing for today")
        #expect(CalendarEventRules.emptyMessage(daysAhead: 1) == "Nothing today or tomorrow")
        #expect(CalendarEventRules.emptyMessage(daysAhead: 7) == "Nothing in the next 7 days")
    }

    @Test func defaultCornerSettingKeepsTheDesignSystemRatio() throws {
        let setting = LiveActivitySettings(defaults: try makeIsolatedDefaults()).albumCornerRadius
        let sizeWithDesignRadius = 24 * LofiMetric.artworkRadius / 5

        #expect(abs(ArtworkCorner.radius(forSize: sizeWithDesignRadius, setting: setting) - LofiMetric.artworkRadius) < 0.001)
    }

    @Test func cornerGrowsWithTheCoverSoEverySizeIsTheSameSquircle() {
        #expect(ArtworkCorner.radius(forSize: 24, setting: 5) == 5)
        #expect(ArtworkCorner.radius(forSize: 18, setting: 4) == 3)
        #expect(ArtworkCorner.radius(forSize: 84, setting: 5) == 17.5)
        #expect(ArtworkCorner.radius(forSize: 72, setting: 0) == 0)
    }

    @Test func legacyEffectsRiseFromMutedToAccent() throws {
        let palette = LofiPalette.named(.duskCafe)

        let colors = VisualizerPalette.colors(for: palette, effect: .peakBars)

        let top = try #require(colors.last?.components)
        #expect(colors.count == 2)
        #expect(abs(top[0] - palette.accent.red) < 0.001)
        #expect(abs(top[2] - palette.accent.blue) < 0.001)
    }

    @Test func equalizerIsPlainTextColorInEveryPalette() throws {
        for name in LofiPaletteName.allCases {
            let palette = LofiPalette.named(name)

            let colors = VisualizerPalette.colors(for: palette, effect: .equalizer)

            let first = try #require(colors.first?.components)
            #expect(colors.first == colors.last)
            #expect(abs(first[0] - palette.text.red) < 0.001)
            #expect(abs(first[1] - palette.text.green) < 0.001)
        }
    }

    @Test func mediaWidgetIsTheOnlyOneLeftOffACard() {
        let open = NookWidgetKind.allCases.filter { $0.chrome == .open }

        #expect(open == [.mediaPlayer])
    }

    @Test func widgetsWithTheirOwnSurfaceAreNeverWrappedInACard() {
        let tiles = NookWidgetKind.allCases.filter { $0.chrome == .tile }

        #expect(tiles == [.mirror, .notes, .pulse])
    }
}
