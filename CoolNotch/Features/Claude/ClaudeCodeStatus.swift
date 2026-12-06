import Foundation

/// What one Claude Code session is doing, as reported by its hooks.
struct ClaudeCodeStatus: Equatable {
    enum Phase: Equatable {
        /// The session is open and has not been given anything to do yet.
        case idle
        case working
        case needsPermission
        case waitingForInput
        case finished

        /// Which session the notch shows when several are open: the one that most needs the user.
        var urgency: Int {
            switch self {
            case .needsPermission: 4
            case .waitingForInput: 3
            case .working: 2
            case .finished: 1
            case .idle: 0
            }
        }

        /// Working and needing permission last until the next hook; the other phases are announcements
        /// that matter at the moment they happen and then fade.
        var isOngoing: Bool {
            self == .working || self == .needsPermission
        }

        var label: String {
            switch self {
            case .idle: "Ready"
            case .working: "Working"
            case .needsPermission: "Waiting for permission"
            case .waitingForInput: "Waiting for you"
            case .finished: "Finished"
            }
        }
    }

    let sessionID: String
    /// Last path component of the session's working directory.
    let projectName: String
    let phase: Phase
    /// The tool currently running (for example "Bash"); nil when the session is idle.
    let detail: String?
    /// What that tool acts on: the command, the file, the address. Shown so a permission can be judged
    /// without switching to the terminal.
    let subject: String?
    /// True while the session's permission hook is waiting for an answer that CoolNotch can give.
    let isAnswerable: Bool

    init(
        sessionID: String,
        projectName: String,
        phase: Phase,
        detail: String?,
        subject: String? = nil,
        isAnswerable: Bool = false
    ) {
        self.sessionID = sessionID
        self.projectName = projectName
        self.phase = phase
        self.detail = detail
        self.subject = subject
        self.isAnswerable = isAnswerable
    }
}

/// A subagent working for a session: it appears when the session starts it and leaves when it stops.
struct ClaudeHelper: Equatable, Identifiable {
    let id: String
    /// The subagent type as Claude Code names it, for example "Explore".
    let type: String?
    /// The tool the subagent is running right now.
    var tool: String?

    var title: String { type ?? "Agent" }
}

/// The answer to a permission request, given from the notch instead of the terminal.
enum ClaudePermissionDecision: Equatable {
    case allow
    case deny

    /// What a `PermissionRequest` hook command prints to decide (code.claude.com/docs/en/hooks): one JSON
    /// object whose `hookSpecificOutput.decision.behavior` is "allow" or "deny".
    var reply: Data {
        let decision = switch self {
        case .allow: #"{"behavior":"allow"}"#
        case .deny: #"{"behavior":"deny","message":"Denied from CoolNotch."}"#
        }
        return Data(#"{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":\#(decision)}}"#.utf8)
    }
}

extension ClaudeCodeStatus {
    /// The tool the session is running or asking to run; nil once the tool no longer matters.
    var activeTool: String? {
        phase.isOngoing ? detail : nil
    }

    /// The current step in one line: "Running Bash", "Allow Bash?", "Finished".
    /// The permission line is a question because that is what the session is asking.
    var summary: String {
        guard let tool = activeTool else { return phase.label }
        return phase == .needsPermission ? "Allow \(tool)?" : "Running \(tool)"
    }

    /// The few characters that fit beside the notch: the tool while working, otherwise the state.
    var wingLabel: String {
        switch phase {
        case .idle: "Ready"
        case .working: detail ?? "Working"
        case .needsPermission: "Allow?"
        case .waitingForInput: "Your turn"
        case .finished: "Done"
        }
    }

    /// The second line of the step card: the state of the step. The card adds how long it has lasted.
    var stepCaption: String {
        switch phase {
        case .idle: "No prompt yet"
        case .working: activeTool == nil ? "Thinking" : "Running"
        case .needsPermission: activeTool == nil ? "Answer in Claude Code" : "Waiting for permission"
        case .waitingForInput: "Reply in Claude Code"
        case .finished: "Turn complete"
        }
    }
}

/// How a phase appears in the notch: how long its live activity stays, and whether the notch glows for it.
extension ClaudeCodeStatus.Phase {
    var activityLifetime: ActivityLifetime {
        isOngoing ? .ongoing : .transient
    }

    var attentionTone: AttentionPulse.Tone? {
        switch self {
        case .needsPermission: .signal
        case .finished: .accent
        case .idle, .working, .waitingForInput: nil
        }
    }
}
