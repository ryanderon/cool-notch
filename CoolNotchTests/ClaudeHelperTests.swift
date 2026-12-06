import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct ClaudeHelperTests {
    private func event(_ kind: ClaudeHookEvent.Kind, helper: String? = "h1", type: String? = "Explore") -> ClaudeHookEvent {
        ClaudeHookEvent(
            sessionID: "a", workingDirectory: "/Users/me/notch", kind: kind,
            helper: helper.map { ClaudeHelperIdentity(id: $0, type: type) }
        )
    }

    @Test func subagentEventsDecodeWithTheirIdentity() throws {
        let json = #"{"session_id":"a","cwd":"/x","hook_event_name":"SubagentStart","agent_id":"h1","agent_type":"Explore"}"#

        let started = try ClaudeHookEvent(payload: Data(json.utf8))
        let stopped = try ClaudeHookEvent(payload: Data(json.replacingOccurrences(of: "Start", with: "Stop").utf8))

        #expect(started.kind == .helperStarted)
        #expect(started.helper == ClaudeHelperIdentity(id: "h1", type: "Explore"))
        #expect(stopped.kind == .helperFinished)
    }

    @Test func aFailedToolIsAFinishedTool() throws {
        let json = #"{"session_id":"a","hook_event_name":"PostToolUseFailure","tool_name":"Bash"}"#

        #expect(try ClaudeHookEvent(payload: Data(json.utf8)).kind == .toolFinished("Bash"))
    }

    @Test func aSubagentJoinsWhenItStartsAndLeavesWhenItStops() {
        var board = ClaudeSessionBoard(applying: [.sample(.toolStarted("Agent"))])

        #expect(board.apply(event(.helperStarted)) == .helpersChanged(sessionID: "a"))
        #expect(board.helpers["a"] == [ClaudeHelper(id: "h1", type: "Explore", tool: nil)])

        #expect(board.apply(event(.helperFinished)) == .helpersChanged(sessionID: "a"))
        #expect(board.helpers["a"] == nil)
        #expect(board.apply(event(.helperFinished)) == nil)
    }

    @Test func aSubagentsToolsShowOnTheSubagentAndTheSessionKeepsItsOwnStep() {
        var board = ClaudeSessionBoard(applying: [.sample(.toolStarted("Agent")), event(.helperStarted)])

        #expect(board.apply(event(.toolStarted("Grep"))) == .helpersChanged(sessionID: "a"))

        #expect(board.helpers["a"]?.first?.tool == "Grep")
        #expect(board.status(of: "a")?.detail == "Agent")

        _ = board.apply(event(.toolFinished("Grep")))
        #expect(board.helpers["a"]?.first?.tool == nil)
        #expect(board.status(of: "a")?.detail == "Agent")
    }

    @Test func aSubagentFirstSeenMidRunIsIntroducedByItsTool() {
        var board = ClaudeSessionBoard()

        _ = board.apply(event(.toolStarted("Read")))

        #expect(board.helpers["a"] == [ClaudeHelper(id: "h1", type: "Explore", tool: "Read")])
        #expect(board.status(of: "a")?.phase == .working)
    }

    @Test func subagentsLeaveWithTheirSessionAndAfterAFailedTurn() {
        var ended = ClaudeSessionBoard(applying: [.sample(.promptSubmitted), event(.helperStarted)])
        var failed = ended

        _ = ended.apply(.sample(.sessionEnded))
        _ = failed.apply(.sample(.turnFailed))

        #expect(ended.helpers.isEmpty)
        #expect(failed.helpers.isEmpty)
    }

    @Test func theHubPublishesSubagentsWithoutAnnouncingASessionChange() {
        let hub = ClaudeHub()
        hub.receive(.sample(.toolStarted("Agent")))
        var changes = 0
        hub.sessionDidChange = { _ in changes += 1 }

        hub.receive(event(.helperStarted))

        #expect(hub.helpers["a"]?.map(\.title) == ["Explore"])
        #expect(changes == 0)

        hub.forgetSessions()
        #expect(hub.helpers.isEmpty)
    }

    @Test func theCrewIsTheHeadlinesSubagentsThenTheOtherSessions() {
        let sessions = [
            ClaudeCodeStatus.sample(.working, detail: "Agent", session: "a", project: "notch"),
            .sample(.finished, session: "b", project: "api")
        ]
        let helpers = [
            "a": [ClaudeHelper(id: "h1", type: "Explore", tool: "Grep"), ClaudeHelper(id: "h2", type: nil, tool: nil)],
            "b": [ClaudeHelper(id: "h3", type: "Plan", tool: nil)]
        ]

        let roster = ClaudeProgressRoster(sessions: sessions, helpers: helpers)

        #expect(roster.headline?.sessionID == "a")
        #expect(roster.crew.map(\.id) == ["h1", "h2", "b"])
        #expect(roster.crew.map(\.title) == ["Explore", "Agent", "api +1"])
        #expect(roster.crew.map(\.isHelper) == [true, true, false])
        #expect(roster.crew.map(\.summary) == ["Running Grep", "Thinking", "Finished"])
        #expect(roster.crew.last?.pose == .done)
    }
}
