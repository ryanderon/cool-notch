import CoreGraphics
import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct TimerDialTests {
    private let dial = TimerDial(range: 1...180, tickSpacing: 8)

    @Test func theChosenMinuteSitsUnderTheMarker() {
        #expect(dial.offset(ofMinute: 25, at: 25) == 0)
        #expect(dial.offset(ofMinute: 30, at: 25) == 40)
        #expect(dial.offset(ofMinute: 20, at: 25.5) == -44)
    }

    @Test func pullingLeftBringsLaterMinutesUnderTheMarker() {
        #expect(dial.position(from: 10, pulledBy: -40) == 15)
        #expect(dial.position(from: 10, pulledBy: 16) == 8)
        #expect(dial.position(from: 10, pulledBy: -4) == 10.5)
    }

    @Test func aPullAndItsOffsetAgree() {
        let position = dial.position(from: 25, pulledBy: -56)

        #expect(dial.offset(ofMinute: 25, at: position) == -56)
    }

    @Test func theEndsGiveWayWithResistance() {
        let pastStart = dial.position(from: 3, pulledBy: 48)
        let pastEnd = dial.position(from: 178, pulledBy: -48)

        #expect(pastStart == 1 - 4 * TimerDial.overscrollResistance)
        #expect(pastEnd == 180 + 4 * TimerDial.overscrollResistance)
    }

    @Test func lettingGoSnapsToTheNearestWholeMinuteInsideTheRange() {
        #expect(dial.snappedMinutes(at: 24.4) == 24)
        #expect(dial.snappedMinutes(at: 24.6) == 25)
        #expect(dial.snappedMinutes(at: 0.2) == 1)
        #expect(dial.snappedMinutes(at: -30) == 1)
        #expect(dial.snappedMinutes(at: 400) == 180)
        #expect(dial.snappedMinutes(at: .nan) == 1)
    }

    @Test func onlyTheTicksInsideTheRulerAreDrawn() {
        #expect(dial.visibleMinutes(at: 25, width: 160) == 15...35)
        #expect(dial.visibleMinutes(at: 25.5, width: 160) == 15...36)
    }

    @Test func theRulerIsPrintedFromZeroAndStopsAtItsLastMinute() {
        #expect(dial.visibleMinutes(at: 3, width: 160) == 0...13)
        #expect(dial.visibleMinutes(at: 178, width: 160) == 168...180)
    }

    @Test func layoutIsWideOnlyWhenTheControlsFitOnOneRow() {
        #expect(TimerLayout(width: 224) == .wide)
        #expect(TimerLayout(width: TimerLayout.narrowestWideWidth) == .wide)
        #expect(TimerLayout(width: 144) == .stacked)
    }
}

@MainActor
struct TimerPreferencesTests {
    @Test func focusAndBreakStartAtTheirUsualLengths() throws {
        let preferences = TimerPreferences(defaults: try makeIsolatedDefaults())

        #expect(preferences.mode == .focus)
        #expect(preferences.minutes == 25)
        #expect(preferences.minutes(for: .rest) == 5)
        #expect(preferences.playsSound)
    }

    @Test func eachModeKeepsItsOwnLength() throws {
        let preferences = TimerPreferences(defaults: try makeIsolatedDefaults())

        preferences.minutes = 40
        preferences.mode = .rest
        preferences.minutes = 12

        #expect(preferences.minutes(for: .focus) == 40)
        #expect(preferences.minutes(for: .rest) == 12)
        preferences.mode = .focus
        #expect(preferences.minutes == 40)
    }

    @Test func choicesSurviveARelaunch() throws {
        let defaults = try makeIsolatedDefaults()
        let preferences = TimerPreferences(defaults: defaults)
        preferences.mode = .rest
        preferences.minutes = 9
        preferences.playsSound = false

        let relaunched = TimerPreferences(defaults: defaults)

        #expect(relaunched.mode == .rest)
        #expect(relaunched.minutes == 9)
        #expect(relaunched.minutes(for: .focus) == 25)
        #expect(!relaunched.playsSound)
    }

    @Test func lengthsStayInsideWhatTheDialCanShow() throws {
        let defaults = try makeIsolatedDefaults()
        defaults.set(0, forKey: "nook.timer.focusMinutes")
        defaults.set(9000, forKey: "nook.timer.breakMinutes")
        let preferences = TimerPreferences(defaults: defaults)

        #expect(preferences.minutes(for: .focus) == 1)
        #expect(preferences.minutes(for: .rest) == 180)
        preferences.minutes = 500
        #expect(preferences.minutes == 180)
    }

    @Test func aCountdownStartsWithTheLengthOfTheSelectedMode() throws {
        let preferences = TimerPreferences(defaults: try makeIsolatedDefaults())
        preferences.mode = .rest

        let countdown = CountdownTimer(preferences: preferences)

        #expect(countdown.duration == 300)
        #expect(countdown.state == .idle)
    }
}
