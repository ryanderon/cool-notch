import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct ClaudeHookEventTests {
    private func decode(_ json: String) throws -> ClaudeHookEvent {
        try ClaudeHookEvent(payload: Data(json.utf8))
    }

    private func payload(_ event: String, extra: String = "") -> String {
        """
        {"session_id":"abc","transcript_path":"/t.jsonl","cwd":"/Users/me/app","permission_mode":"default",
         "hook_event_name":"\(event)"\(extra)}
        """
    }

    @Test(arguments: [
        ("SessionStart", ClaudeHookEvent.Kind.sessionStarted),
        ("UserPromptSubmit", .promptSubmitted),
        ("Stop", .turnFinished),
        ("StopFailure", .turnFailed),
        ("SessionEnd", .sessionEnded)
    ])
    func eventsWithoutPayloadDecode(name: String, kind: ClaudeHookEvent.Kind) throws {
        let event = try decode(payload(name, extra: #","source":"startup","prompt":"hello","reason":"other""#))

        #expect(event == ClaudeHookEvent(sessionID: "abc", workingDirectory: "/Users/me/app", kind: kind))
    }

    @Test func toolEventsCarryTheToolName() throws {
        let tool = #","tool_name":"Bash","tool_input":{"command":"ls"},"tool_use_id":"toolu_1""#

        #expect(try decode(payload("PreToolUse", extra: tool)).kind == .toolStarted("Bash"))
        let finished = payload("PostToolUse", extra: tool + #","tool_response":"ok""#)

        #expect(try decode(finished).kind == .toolFinished("Bash"))
        #expect(try decode(payload("PermissionRequest", extra: tool)).kind == .permissionRequested(tool: "Bash"))
    }

    @Test func permissionPromptNotificationRequestsPermission() throws {
        let notification = payload("Notification", extra: #","notification_type":"permission_prompt","message":"x""#)

        let event = try decode(notification)

        #expect(event.kind == .permissionRequested(tool: nil))
    }

    @Test(arguments: ["idle_prompt", "elicitation_dialog", "agent_needs_input"])
    func notificationsThatWaitForTheUserRequestInput(type: String) throws {
        let event = try decode(payload("Notification", extra: #","notification_type":"\#(type)""#))

        #expect(event.kind == .inputRequested)
    }

    @Test func otherNotificationsAreUntracked() {
        #expect(throws: ClaudeHookEventError.untrackedEvent("Notification/auth_success")) {
            try decode(payload("Notification", extra: #","notification_type":"auth_success""#))
        }
        #expect(throws: ClaudeHookEventError.untrackedEvent("Notification/unknown")) {
            try decode(payload("Notification"))
        }
    }

    @Test func unknownEventsAreUntracked() {
        #expect(throws: ClaudeHookEventError.untrackedEvent("PreCompact")) {
            try decode(payload("PreCompact"))
        }
    }

    @Test(arguments: [
        "", "not json", "[1,2]", #"{"session_id":"abc""#,
        #"{"hook_event_name":"Stop"}"#,
        #"{"session_id":"","hook_event_name":"Stop"}"#,
        #"{"session_id":7,"hook_event_name":"Stop"}"#
    ])
    func malformedPayloadsThrowInsteadOfCrashing(json: String) {
        #expect(throws: ClaudeHookEventError.malformedPayload) {
            try decode(json)
        }
    }

    @Test func missingWorkingDirectoryIsAllowed() throws {
        let event = try decode(#"{"session_id":"abc","hook_event_name":"Stop"}"#)

        #expect(event == ClaudeHookEvent(sessionID: "abc", kind: .turnFinished))
    }
}
