import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct ClaudePermissionTests {
    private func decode(_ event: String, extra: String) throws -> ClaudeHookEvent {
        let json = #"{"session_id":"a","cwd":"/Users/me/notch","hook_event_name":"\#(event)"\#(extra)}"#
        return try ClaudeHookEvent(payload: Data(json.utf8))
    }

    private func request(tool: String = "Bash", subject: String? = "rm -rf build", helper: String? = nil) -> ClaudeHookEvent {
        var event = ClaudeHookEvent(
            sessionID: "a", workingDirectory: "/Users/me/notch", kind: .permissionRequested(tool: tool),
            toolSubject: subject, helper: helper.map { ClaudeHelperIdentity(id: $0, type: "Explore") }
        )
        event.awaitsAnswer = true
        return event
    }

    // MARK: Decoding

    @Test func thePermissionRequestHookWaitsForAnAnswerAndTheNotificationDoesNot() throws {
        let tool = #","tool_name":"Bash","tool_input":{"command":"rm -rf build","description":"Clean"}"#

        let request = try decode("PermissionRequest", extra: tool)
        let notification = try decode("Notification", extra: #","notification_type":"permission_prompt""#)

        #expect(request.awaitsAnswer)
        #expect(request.toolSubject == "rm -rf build")
        #expect(!notification.awaitsAnswer)
        #expect(try !decode("PreToolUse", extra: tool).awaitsAnswer)
    }

    @Test(arguments: [
        (#"{"file_path":"/tmp/a.swift","content":"long"}"#, "/tmp/a.swift"),
        (#"{"url":"https://example.com","prompt":"read"}"#, "https://example.com"),
        (#"{"pattern":"TODO","path":"Sources"}"#, "TODO"),
        (#"{"path":"Sources"}"#, "Sources"),
        (#"{"description":"Find callers","prompt":"look around"}"#, "Find callers")
    ])
    func theSubjectIsTheFieldThatSaysWhatTheToolActsOn(input: String, subject: String) throws {
        let event = try decode("PreToolUse", extra: #","tool_name":"X","tool_input":\#(input)"#)

        #expect(event.toolSubject == subject)
    }

    @Test func anInputWithNothingToShowHasNoSubject() throws {
        let shapes = [#"{}"#, #"{"command":["ls","-la"]}"#, #"{"command":"   "}"#, #"{"todos":[{"id":1}]}"#]

        for input in shapes {
            #expect(try decode("PreToolUse", extra: #","tool_name":"X","tool_input":\#(input)"#).toolSubject == nil)
        }
    }

    @Test func aPastedScriptIsCutToAReadableLength() throws {
        let script = String(repeating: "x", count: 5_000)

        let event = try decode("PermissionRequest", extra: #","tool_name":"Bash","tool_input":{"command":"\#(script)"}"#)

        #expect(event.toolSubject?.count == ClaudeToolInput.maximumSubjectLength)
    }

    // MARK: Board

    @Test func aWaitingRequestIsAnswerableAndShowsItsSubject() {
        let board = ClaudeSessionBoard(applying: [.sample(.toolStarted("Bash")), request()])

        let status = board.status(of: "a")
        #expect(status?.phase == .needsPermission)
        #expect(status?.isAnswerable == true)
        #expect(status?.subject == "rm -rf build")
        #expect(status?.summary == "Allow Bash?")
    }

    @Test func aRequestNobodyWaitsOnIsShownButNotAnswerable() {
        var event = request()
        event.awaitsAnswer = false

        let board = ClaudeSessionBoard(applying: [event])

        #expect(board.status(of: "a")?.isAnswerable == false)
        #expect(board.status(of: "a")?.subject == "rm -rf build")
    }

    @Test func theNotificationThatFollowsKeepsTheRequestAnswerable() {
        var board = ClaudeSessionBoard(applying: [request()])

        let change = board.apply(.sample(.permissionRequested(tool: nil)))

        #expect(change == nil)
        #expect(board.status(of: "a")?.isAnswerable == true)
        #expect(board.status(of: "a")?.subject == "rm -rf build")
    }

    @Test func handingTheRequestBackKeepsThePromptButNotTheButtons() {
        var board = ClaudeSessionBoard(applying: [request()])

        let change = board.withdrawAnswer(for: "a")

        #expect(change == .updated(ClaudeCodeStatus(
            sessionID: "a", projectName: "notch", phase: .needsPermission, detail: "Bash", subject: "rm -rf build"
        )))
        #expect(board.withdrawAnswer(for: "a") == nil)
    }

    @Test func allowingRunsTheToolAndDenyingSendsClaudeBackToThinking() {
        var allowed = ClaudeSessionBoard(applying: [request()])
        var denied = allowed

        _ = allowed.settlePermission(for: "a", with: .allow)
        _ = denied.settlePermission(for: "a", with: .deny)

        #expect(allowed.status(of: "a") == ClaudeCodeStatus(
            sessionID: "a", projectName: "notch", phase: .working, detail: "Bash", subject: "rm -rf build"
        ))
        #expect(denied.status(of: "a") == .sample(.working))
        #expect(allowed.settlePermission(for: "a", with: .allow) == nil)
    }

    @Test func anyLaterStepOfTheSessionEndsTheRequest() {
        for next in [ClaudeHookEvent.Kind.toolFinished("Bash"), .turnFinished, .promptSubmitted] {
            let board = ClaudeSessionBoard(applying: [request(), .sample(next)])

            #expect(board.status(of: "a")?.isAnswerable == false)
            #expect(board.status(of: "a")?.phase != .needsPermission)
        }
    }

    @Test func subagentsWorkingAlongsideDoNotAnswerSomeoneElsesPrompt() {
        let other = ClaudeHelperIdentity(id: "h2", type: "Explore")
        let bystander = ClaudeHookEvent(sessionID: "a", kind: .toolStarted("Grep"), helper: other)
        let asker = ClaudeHookEvent(
            sessionID: "a", kind: .toolFinished("Bash"), helper: ClaudeHelperIdentity(id: "h1", type: "Explore")
        )
        var board = ClaudeSessionBoard(applying: [request(helper: "h1"), bystander])
        #expect(board.status(of: "a")?.isAnswerable == true)

        _ = board.apply(asker)

        #expect(board.status(of: "a")?.phase == .working)
    }

    // MARK: Answers

    @Test(arguments: [(ClaudePermissionDecision.allow, "allow"), (.deny, "deny")])
    func theReplyIsTheDecisionObjectClaudeCodeDocuments(decision: ClaudePermissionDecision, behavior: String) throws {
        let reply = try OrderedJSON(parsing: decision.reply)

        #expect(reply["hookSpecificOutput"]?["hookEventName"] == .string("PermissionRequest"))
        #expect(reply["hookSpecificOutput"]?["decision"]?["behavior"] == .string(behavior))
        #expect(reply.members?.count == 1)
    }

    @Test func onlyADenialExplainsItselfToClaude() throws {
        let allow = try OrderedJSON(parsing: ClaudePermissionDecision.allow.reply)
        let deny = try OrderedJSON(parsing: ClaudePermissionDecision.deny.reply)

        #expect(allow["hookSpecificOutput"]?["decision"]?["message"] == nil)
        #expect(deny["hookSpecificOutput"]?["decision"]?["message"] == .string("Denied from CoolNotch."))
    }

    @Test func aRequestIsNeverHeldWhileTheInstalledHooksCannotCarryAnAnswer() {
        let hub = ClaudeHub()
        hub.answerWindow = .seconds(60)

        // No socket is open and the hooks have not been checked, so nothing could deliver an answer.
        hub.receive(request(), from: ClaudeHookConnection(serial: 1))

        #expect(hub.sessions.first?.phase == .needsPermission)
        #expect(hub.sessions.first?.isAnswerable == false)
    }

    @Test func answeringWithNothingWaitingChangesNothing() {
        let hub = ClaudeHub()
        hub.receive(.sample(.permissionRequested(tool: "Bash")))

        hub.answer("a", with: .allow)

        #expect(hub.sessions.first?.phase == .needsPermission)
    }

    @Test func theAnswerWindowFollowsTheSettings() throws {
        let settings = ClaudeSettings(defaults: try makeIsolatedDefaults())
        #expect(settings.answerWindow == .seconds(60))

        settings.answerWindowSeconds = 15
        #expect(settings.answerWindow == .seconds(15))

        settings.answersPermissions = false
        #expect(settings.answerWindow == nil)
    }
}
