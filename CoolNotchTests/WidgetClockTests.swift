import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct WidgetClockTests {
    private let anchor = Date(timeIntervalSince1970: 4_000_000)

    private func track(duration: TimeInterval, position: TimeInterval, isPlaying: Bool = true) -> NowPlaying {
        NowPlaying(trackID: "id", title: "Song", artist: "Artist", album: "", duration: duration,
                   isPlaying: isPlaying, position: position, positionDate: anchor)
    }

    @Test func ticksLandOnWholeSecondsAfterTheAnchor() throws {
        let schedule = TickSchedule(anchor: anchor, end: anchor.addingTimeInterval(60))

        let delay = try #require(schedule.delayUntilNextTick(after: anchor.addingTimeInterval(2.25)))

        #expect(abs(delay - 0.75) < 0.0001)
    }

    @Test func aTickExactlyOnTheSecondWaitsAFullInterval() {
        let schedule = TickSchedule(anchor: anchor, end: anchor.addingTimeInterval(60))

        #expect(schedule.delayUntilNextTick(after: anchor.addingTimeInterval(3)) == 1)
    }

    @Test func theLastTickStopsAtTheEndAndThenTickingIsOver() throws {
        let end = anchor.addingTimeInterval(10.4)
        let schedule = TickSchedule(anchor: anchor, end: end)

        let delay = try #require(schedule.delayUntilNextTick(after: anchor.addingTimeInterval(10)))

        #expect(abs(delay - 0.4) < 0.0001)
        #expect(schedule.delayUntilNextTick(after: end) == nil)
    }

    @Test func aCountdownAnchoredAtItsEndTicksWhenTheShownSecondChanges() throws {
        let end = anchor.addingTimeInterval(90)
        let schedule = TickSchedule(anchor: end, end: end)

        let delay = try #require(schedule.delayUntilNextTick(after: end.addingTimeInterval(-59.3)))

        #expect(abs(delay - 0.3) < 0.0001)
    }

    @Test func clockTextUsesMinutesThenHours() {
        #expect(ClockText.minutesSeconds(0) == "0:00")
        #expect(ClockText.minutesSeconds(79.9) == "1:19")
        #expect(ClockText.minutesSeconds(600) == "10:00")
        #expect(ClockText.minutesSeconds(3723) == "1:02:03")
        #expect(ClockText.minutesSeconds(-5) == "0:00")
        #expect(ClockText.minutesSeconds(.infinity) == "0:00")
    }

    @Test func readingFollowsThePlayingTrack() {
        let reading = PlaybackReading(track: track(duration: 200, position: 40), at: anchor.addingTimeInterval(10))

        #expect(reading.elapsed == 50)
        #expect(reading.fraction == 0.25)
        #expect(reading.elapsedText == "0:50")
        #expect(reading.durationText == "3:20")
    }

    @Test func readingNeverRunsBehindTheReportedPositionOrPastTheEnd() {
        let playing = track(duration: 200, position: 40)

        #expect(PlaybackReading(track: playing, at: anchor.addingTimeInterval(-3)).elapsed == 40)
        #expect(PlaybackReading(track: playing, at: anchor.addingTimeInterval(900)).fraction == 1)
    }

    @Test func pausedTrackStaysAtItsPosition() {
        let paused = track(duration: 200, position: 40, isPlaying: false)

        #expect(PlaybackReading(track: paused, at: anchor.addingTimeInterval(30)).elapsed == 40)
        #expect(paused.scrubberSchedule == nil)
    }

    @Test func liveStreamHasNoDurationAndAnEmptyBar() {
        let reading = PlaybackReading(track: track(duration: 0, position: 12), at: anchor.addingTimeInterval(3))

        #expect(reading.elapsed == 15)
        #expect(reading.fraction == 0)
        #expect(reading.durationText == "Live")
    }

    @Test func scrubberStopsTickingWhenTheTrackEnds() {
        let schedule = track(duration: 200, position: 40).scrubberSchedule

        #expect(schedule == TickSchedule(anchor: anchor, end: anchor.addingTimeInterval(160)))
    }

    @Test func pausedCountdownReportsHowMuchIsLeft() throws {
        let countdown = CountdownTimer(preferences: TimerPreferences(defaults: try makeIsolatedDefaults()))
        countdown.start(minutes: 10)
        countdown.pause()
        defer { countdown.reset() }

        let remaining = countdown.remaining(at: Date())

        #expect(remaining > 599 && remaining <= 600)
        #expect(countdown.duration == 600)
    }
}
