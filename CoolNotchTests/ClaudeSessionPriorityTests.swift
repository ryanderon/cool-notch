import Foundation
import Testing
@testable import CoolNotch

/// Which of several sessions the notch shows.
@MainActor
struct ClaudeSessionPriorityTests {
    @Test func mostUrgentFollowsThePhasePriority() {
        var board = ClaudeSessionBoard(applying: [
            .sample(.sessionStarted, session: "idle"),
            .sample(.turnFinished, session: "finished"),
            .sample(.promptSubmitted, session: "working")
        ])
        #expect(board.mostUrgent?.sessionID == "working")

        _ = board.apply(.sample(.turnFailed, session: "waiting"))
        #expect(board.mostUrgent?.sessionID == "waiting")

        _ = board.apply(.sample(.permissionRequested(tool: "Bash"), session: "permission"))
        #expect(board.mostUrgent?.sessionID == "permission")

        _ = board.apply(.sample(.promptSubmitted, session: "later"))
        #expect(board.mostUrgent?.sessionID == "permission")
    }

    @Test func mostRecentlyChangedSessionWinsATie() {
        var board = ClaudeSessionBoard(applying: [
            .sample(.promptSubmitted, session: "a"),
            .sample(.promptSubmitted, session: "b")
        ])
        #expect(board.mostUrgent?.sessionID == "b")

        _ = board.apply(.sample(.toolStarted("Read"), session: "a"))
        #expect(board.mostUrgent?.sessionID == "a")
    }

    @Test func emptyBoardHasNothingUrgent() {
        #expect(ClaudeSessionBoard().mostUrgent == nil)
    }

    @Test func staleWaitingSessionDoesNotHideOneThatIsWorking() {
        let board = ClaudeSessionBoard(applying: [
            .sample(.turnFailed, session: "stale"),
            .sample(.promptSubmitted, session: "busy")
        ])

        #expect(board.activity(afterChangeTo: "busy")?.sessionID == "busy")
    }

    @Test func sessionThatJustStartedWaitingOutranksOneThatIsWorking() {
        let board = ClaudeSessionBoard(applying: [
            .sample(.promptSubmitted, session: "busy"),
            .sample(.turnFailed, session: "asking")
        ])

        #expect(board.activity(afterChangeTo: "asking")?.sessionID == "asking")
    }

    @Test func finishedSessionDoesNotReplaceOneThatIsWorking() {
        let board = ClaudeSessionBoard(applying: [
            .sample(.promptSubmitted, session: "busy"),
            .sample(.turnFinished, session: "done")
        ])

        #expect(board.activity(afterChangeTo: "done")?.sessionID == "busy")
    }

    @Test func permissionRequestOutranksEverythingEvenWhenAnotherSessionChanges() {
        let board = ClaudeSessionBoard(applying: [
            .sample(.permissionRequested(tool: "Bash"), session: "blocked"),
            .sample(.turnFinished, session: "done")
        ])

        #expect(board.activity(afterChangeTo: "done")?.sessionID == "blocked")
    }

    @Test func finishedSessionIsShownWhenNothingElseIsBusy() {
        let board = ClaudeSessionBoard(applying: [.sample(.turnFinished, session: "done")])

        #expect(board.activity(afterChangeTo: "done") == .sample(.finished, session: "done"))
    }

    @Test func newIdleSessionIsNotShown() {
        let board = ClaudeSessionBoard(applying: [.sample(.sessionStarted)])

        #expect(board.activity(afterChangeTo: "a") == nil)
    }

    @Test func endedSessionHandsTheNotchToOneThatIsStillBusy() {
        var board = ClaudeSessionBoard(applying: [
            .sample(.promptSubmitted, session: "busy"),
            .sample(.permissionRequested(tool: "Bash"), session: "gone")
        ])

        _ = board.apply(.sample(.sessionEnded, session: "gone"))

        #expect(board.activity(afterChangeTo: "gone")?.sessionID == "busy")
    }

    @Test func endedSessionLeavesNothingToShowWhenTheRestAreQuiet() {
        var board = ClaudeSessionBoard(applying: [
            .sample(.turnFinished, session: "done"),
            .sample(.promptSubmitted, session: "gone")
        ])

        _ = board.apply(.sample(.sessionEnded, session: "gone"))

        #expect(board.activity(afterChangeTo: "gone") == nil)
    }

    @Test func removeAllForgetsEverySession() {
        var board = ClaudeSessionBoard(applying: [.sample(.promptSubmitted), .sample(.promptSubmitted, session: "b")])

        board.removeAll()

        #expect(board.sessions.isEmpty)
        #expect(board.mostUrgent == nil)
    }
}
