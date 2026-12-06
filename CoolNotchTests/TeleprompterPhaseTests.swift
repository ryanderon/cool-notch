import Testing
@testable import CoolNotch

@MainActor
struct TeleprompterPhaseTests {
    private let countdown = TeleprompterPhase.countdownLength

    @Test func countdownRunsThreeTwoOneThenScrolls() {
        var phase = TeleprompterPhase.ready.toggled(countdownLength: countdown)
        var seen: [TeleprompterPhase] = [phase]
        while phase != .scrolling {
            phase = phase.ticked
            seen.append(phase)
        }

        #expect(seen == [
            .countingDown(secondsLeft: 3), .countingDown(secondsLeft: 2), .countingDown(secondsLeft: 1), .scrolling
        ])
    }

    @Test func tickingOutsideTheCountdownChangesNothing() {
        for phase in [TeleprompterPhase.ready, .scrolling, .paused, .finished] {
            #expect(phase.ticked == phase)
        }
    }

    @Test func withoutCountdownPlayScrollsAtOnce() {
        #expect(TeleprompterPhase.ready.toggled(countdownLength: 0) == .scrolling)
        #expect(TeleprompterPhase.finished.toggled(countdownLength: 0) == .scrolling)
    }

    @Test func playDuringTheCountdownCancelsIt() {
        #expect(TeleprompterPhase.countingDown(secondsLeft: 2).toggled(countdownLength: countdown) == .ready)
    }

    @Test func pauseAndResumeSkipTheCountdown() {
        #expect(TeleprompterPhase.scrolling.toggled(countdownLength: countdown) == .paused)
        #expect(TeleprompterPhase.paused.toggled(countdownLength: countdown) == .scrolling)
    }

    @Test func playAtTheEndCountsDownAgain() {
        #expect(TeleprompterPhase.finished.toggled(countdownLength: countdown) == .countingDown(secondsLeft: 3))
    }

    @Test func losingThePanelStopsWhateverWasRunning() {
        #expect(TeleprompterPhase.scrolling.interrupted == .paused)
        #expect(TeleprompterPhase.countingDown(secondsLeft: 1).interrupted == .ready)
        #expect(TeleprompterPhase.paused.interrupted == .paused)
        #expect(TeleprompterPhase.finished.interrupted == .finished)
        #expect(TeleprompterPhase.ready.interrupted == .ready)
    }

    @Test func onlyScrollingMovesTheText() {
        #expect(TeleprompterPhase.scrolling.motion == .rolling)
        #expect(TeleprompterPhase.ready.motion == .rewound)
        #expect(TeleprompterPhase.countingDown(secondsLeft: 3).motion == .rewound)
        #expect(TeleprompterPhase.paused.motion == .held)
        #expect(TeleprompterPhase.finished.motion == .held)
    }

    @Test func runningCoversCountdownAndScroll() {
        #expect(TeleprompterPhase.countingDown(secondsLeft: 3).isRunning)
        #expect(TeleprompterPhase.scrolling.isRunning)
        #expect(!TeleprompterPhase.ready.isRunning)
        #expect(!TeleprompterPhase.paused.isRunning)
        #expect(!TeleprompterPhase.finished.isRunning)
    }
}
