import Foundation

nonisolated enum ClaudeHookEventError: Error, Equatable {
    /// The payload is not the JSON object a Claude Code hook writes to its command's stdin.
    case malformedPayload
    /// A hook event CoolNotch does not track, or a notification type that says nothing about the session's phase.
    case untrackedEvent(String)
}

/// A subagent a session started with the Agent tool, as hooks name it.
nonisolated struct ClaudeHelperIdentity: Equatable, Sendable {
    let id: String
    /// The subagent type, for example "Explore"; nil when the hook did not say.
    let type: String?
}

/// One Claude Code hook invocation, reduced to what the notch shows.
/// Field names follow the hooks reference at code.claude.com/docs/en/hooks: every event carries
/// `session_id`, `cwd`, and `hook_event_name`; tool events add `tool_name` and `tool_input`; `Notification`
/// adds `notification_type`; subagent events, and tool events inside a subagent, add `agent_id` and `agent_type`.
nonisolated struct ClaudeHookEvent: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case sessionStarted
        case promptSubmitted
        case toolStarted(String?)
        case toolFinished(String?)
        case permissionRequested(tool: String?)
        case inputRequested
        case helperStarted
        case helperFinished
        case turnFinished
        case turnFailed
        case sessionEnded
    }

    let sessionID: String
    let workingDirectory: String?
    let kind: Kind
    /// What the tool would act on: the command, the file, the address. Nil when the event names no tool
    /// or the tool's input has nothing short enough to show.
    let toolSubject: String?
    /// The subagent the event is about or came from; nil for the session itself.
    let helper: ClaudeHelperIdentity?
    /// True for the `PermissionRequest` hook itself, whose command stays running until it is answered.
    /// The `permission_prompt` notification that follows reports the same prompt and cannot be answered.
    var awaitsAnswer: Bool

    init(
        sessionID: String,
        workingDirectory: String? = nil,
        kind: Kind,
        toolSubject: String? = nil,
        helper: ClaudeHelperIdentity? = nil
    ) {
        self.sessionID = sessionID
        self.workingDirectory = workingDirectory
        self.kind = kind
        self.toolSubject = toolSubject
        self.helper = helper
        awaitsAnswer = false
    }

    init(payload: Data) throws {
        let wire: Wire
        do {
            wire = try JSONDecoder().decode(Wire.self, from: payload)
        } catch {
            throw ClaudeHookEventError.malformedPayload
        }
        guard !wire.sessionID.isEmpty else { throw ClaudeHookEventError.malformedPayload }
        self.init(
            sessionID: wire.sessionID,
            workingDirectory: wire.workingDirectory,
            kind: try Self.kind(of: wire),
            toolSubject: wire.toolInput?.subject,
            helper: wire.agentID.map { ClaudeHelperIdentity(id: $0, type: wire.agentType) }
        )
        awaitsAnswer = wire.eventName == "PermissionRequest"
    }

    private static let payloadFreeKinds: [String: Kind] = [
        "SessionStart": .sessionStarted,
        "UserPromptSubmit": .promptSubmitted,
        "SubagentStart": .helperStarted,
        "SubagentStop": .helperFinished,
        "Stop": .turnFinished,
        "StopFailure": .turnFailed,
        "SessionEnd": .sessionEnded
    ]

    private static func kind(of wire: Wire) throws -> Kind {
        if let kind = payloadFreeKinds[wire.eventName] { return kind }
        switch wire.eventName {
        case "PreToolUse": return .toolStarted(wire.toolName)
        case "PostToolUse", "PostToolUseFailure": return .toolFinished(wire.toolName)
        case "PermissionRequest": return .permissionRequested(tool: wire.toolName)
        case "Notification": return try notificationKind(wire.notificationType)
        default: throw ClaudeHookEventError.untrackedEvent(wire.eventName)
        }
    }

    private static func notificationKind(_ type: String?) throws -> Kind {
        switch type {
        case "permission_prompt": return .permissionRequested(tool: nil)
        case "idle_prompt", "elicitation_dialog", "agent_needs_input": return .inputRequested
        default: throw ClaudeHookEventError.untrackedEvent("Notification/\(type ?? "unknown")")
        }
    }

    private struct Wire: Decodable {
        let sessionID: String
        let eventName: String
        let workingDirectory: String?
        let toolName: String?
        let toolInput: ClaudeToolInput?
        let notificationType: String?
        let agentID: String?
        let agentType: String?

        enum CodingKeys: String, CodingKey {
            case sessionID = "session_id"
            case eventName = "hook_event_name"
            case workingDirectory = "cwd"
            case toolName = "tool_name"
            case toolInput = "tool_input"
            case notificationType = "notification_type"
            case agentID = "agent_id"
            case agentType = "agent_type"
        }
    }
}

/// The one field of a tool's input that says what the call is about. Every tool has its own input shape,
/// so this reads the first of the fields Claude Code's built-in tools use for a command, a file, or an address.
nonisolated struct ClaudeToolInput: Decodable, Equatable {
    /// Long enough for a real command, short enough that a pasted script does not travel through the app.
    static let maximumSubjectLength = 600

    let subject: String?

    private enum Field: String, CodingKey, CaseIterable {
        case command
        case filePath = "file_path"
        case notebookPath = "notebook_path"
        case pattern
        case query
        case url
        case path
        case description
        case prompt
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Field.self)
        var found: String?
        for field in Field.allCases where found == nil {
            do {
                found = try container.decodeIfPresent(String.self, forKey: field)
            } catch DecodingError.typeMismatch {
                // A tool may use the same name for a list or an object; that is not a subject.
                continue
            }
        }
        let trimmed = found?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        subject = trimmed.isEmpty ? nil : String(trimmed.prefix(Self.maximumSubjectLength))
    }
}
