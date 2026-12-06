import Foundation
import Testing
@testable import CoolNotch

/// Shorthand shared by the Claude session suites.
extension ClaudeHookEvent {
    static func sample(
        _ kind: Kind,
        session: String = "a",
        directory: String? = "/Users/me/Projects/notch"
    ) -> ClaudeHookEvent {
        ClaudeHookEvent(sessionID: session, workingDirectory: directory, kind: kind)
    }
}

extension ClaudeSessionBoard {
    init(applying events: [ClaudeHookEvent]) {
        self.init()
        for event in events {
            _ = apply(event)
        }
    }
}

extension ClaudeCodeStatus {
    static func sample(
        _ phase: Phase,
        detail: String? = nil,
        session: String = "a",
        project: String = "notch"
    ) -> ClaudeCodeStatus {
        ClaudeCodeStatus(sessionID: session, projectName: project, phase: phase, detail: detail)
    }
}

@MainActor
struct ClaudeSessionBoardTests {
    @Test func sessionStartAddsAnIdleSessionNamedAfterItsDirectory() {
        var board = ClaudeSessionBoard()

        let change = board.apply(.sample(.sessionStarted))

        #expect(change == .updated(.sample(.idle)))
        #expect(board.sessions == [.sample(.idle)])
    }

    @Test func promptSubmitMeansWorking() {
        var board = ClaudeSessionBoard(applying: [.sample(.sessionStarted)])

        #expect(board.apply(.sample(.promptSubmitted)) == .updated(.sample(.working)))
    }

    @Test func toolUseKeepsWorkingAndNamesTheTool() {
        var board = ClaudeSessionBoard(applying: [.sample(.promptSubmitted)])

        #expect(board.apply(.sample(.toolStarted("Bash"))) == .updated(.sample(.working, detail: "Bash")))
        #expect(board.apply(.sample(.toolFinished("Bash"))) == .updated(.sample(.working)))
        #expect(board.apply(.sample(.toolFinished("Edit"))) == nil)
    }

    @Test func aStepStartsWhenTheStatusChangesAndNotOnRepeats() {
        var board = ClaudeSessionBoard()
        let first = Date(timeIntervalSince1970: 100)
        _ = board.apply(.sample(.toolStarted("Bash")), at: first)
        _ = board.apply(.sample(.toolStarted("Bash")), at: first.addingTimeInterval(5))
        #expect(board.stepStart(of: "a") == first)

        _ = board.apply(.sample(.toolStarted("Edit")), at: first.addingTimeInterval(9))
        #expect(board.stepStart(of: "a") == first.addingTimeInterval(9))

        _ = board.apply(.sample(.sessionEnded))
        #expect(board.stepStart(of: "a") == nil)
    }

    @Test func permissionRequestNeedsPermissionForThatTool() {
        var board = ClaudeSessionBoard(applying: [.sample(.toolStarted("Bash"))])

        let change = board.apply(.sample(.permissionRequested(tool: "Bash")))

        #expect(change == .updated(.sample(.needsPermission, detail: "Bash")))
    }

    @Test func permissionNotificationAfterTheRequestChangesNothing() {
        var board = ClaudeSessionBoard(applying: [.sample(.permissionRequested(tool: "Bash"))])

        #expect(board.apply(.sample(.permissionRequested(tool: nil))) == nil)
        #expect(board.sessions == [.sample(.needsPermission, detail: "Bash")])
    }

    @Test func toolFinishingAfterPermissionMeansWorkingAgain() {
        var board = ClaudeSessionBoard(applying: [.sample(.permissionRequested(tool: "Bash"))])

        #expect(board.apply(.sample(.toolFinished("Bash"))) == .updated(.sample(.working)))
    }

    @Test func stopMeansFinishedWithNoTool() {
        var board = ClaudeSessionBoard(applying: [.sample(.toolStarted("Bash"))])

        #expect(board.apply(.sample(.turnFinished)) == .updated(.sample(.finished)))
    }

    @Test func failedTurnWaitsForTheUser() {
        var board = ClaudeSessionBoard(applying: [.sample(.promptSubmitted)])

        #expect(board.apply(.sample(.turnFailed)) == .updated(.sample(.waitingForInput)))
    }

    @Test func inputRequestAfterATurnMeansWaiting() {
        var board = ClaudeSessionBoard(applying: [.sample(.turnFinished)])

        #expect(board.apply(.sample(.inputRequested)) == .updated(.sample(.waitingForInput)))
    }

    @Test func inputRequestOnAnUntouchedSessionIsNotNews() {
        var board = ClaudeSessionBoard(applying: [.sample(.sessionStarted)])

        #expect(board.apply(.sample(.inputRequested)) == nil)
        #expect(board.sessions == [.sample(.idle)])
    }

    @Test func restartOfAKnownSessionKeepsWhatItWasDoing() {
        var board = ClaudeSessionBoard(applying: [.sample(.toolStarted("Bash"))])

        #expect(board.apply(.sample(.sessionStarted)) == nil)
        #expect(board.sessions == [.sample(.working, detail: "Bash")])
    }

    @Test func sessionEndRemovesTheSession() {
        var board = ClaudeSessionBoard(applying: [.sample(.promptSubmitted), .sample(.promptSubmitted, session: "b")])

        #expect(board.apply(.sample(.sessionEnded)) == .ended(sessionID: "a"))
        #expect(board.sessions.map(\.sessionID) == ["b"])
    }

    @Test func sessionEndOfAnUnknownSessionIsIgnored() {
        var board = ClaudeSessionBoard()

        #expect(board.apply(.sample(.sessionEnded)) == nil)
    }

    @Test func eventWithoutDirectoryKeepsTheKnownProjectName() {
        var board = ClaudeSessionBoard(applying: [.sample(.sessionStarted)])

        let change = board.apply(.sample(.promptSubmitted, directory: nil))

        #expect(change == .updated(.sample(.working)))
    }

    @Test func sessionNeverSeenWithADirectoryGetsAGenericName() {
        var board = ClaudeSessionBoard()

        let change = board.apply(.sample(.promptSubmitted, directory: nil))

        #expect(change == .updated(.sample(.working, project: "Claude Code")))
    }

    @Test func sessionsStayInTheOrderTheyWereFirstSeen() {
        let board = ClaudeSessionBoard(applying: [
            .sample(.promptSubmitted, session: "a"),
            .sample(.promptSubmitted, session: "b"),
            .sample(.turnFinished, session: "a")
        ])

        #expect(board.sessions.map(\.sessionID) == ["a", "b"])
    }
}
