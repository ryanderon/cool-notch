import Foundation

/// One character in the row under the headline: a subagent of the headline session, or another session.
struct ClaudeCrewMember: Equatable, Identifiable {
    /// The session or subagent id; the character's looks come from it.
    let id: String
    let title: String
    let pose: ClaudeCharacterPose
    let isHelper: Bool
    /// What it is doing in words, for the tooltip and VoiceOver.
    let summary: String

    init(helper: ClaudeHelper) {
        id = helper.id
        title = helper.title
        pose = ClaudeCharacterPose(helper: helper)
        isHelper = true
        summary = helper.tool.map { "Running \($0)" } ?? "Thinking"
    }

    /// `helperCount` subagents of another session are folded into its title instead of crowding the row.
    init(session: ClaudeCodeStatus, helperCount: Int) {
        id = session.sessionID
        title = helperCount > 0 ? "\(session.projectName) +\(helperCount)" : session.projectName
        pose = ClaudeCharacterPose(status: session)
        isHelper = false
        summary = session.summary
    }
}

/// The open sessions as the Progress pane lays them out: one headline, and everyone else as a row of
/// characters.
struct ClaudeProgressRoster: Equatable {
    /// The session that most needs the user. Among equally urgent sessions the one opened first wins, so
    /// the headline does not jump between two sessions that are both working.
    let headline: ClaudeCodeStatus?
    /// Every other session, in the order they were opened.
    let others: [ClaudeCodeStatus]
    /// The headline's subagents first (they are part of what the headline is doing), then the other sessions.
    let crew: [ClaudeCrewMember]

    init(sessions: [ClaudeCodeStatus], helpers: [String: [ClaudeHelper]] = [:]) {
        var headline: ClaudeCodeStatus?
        for session in sessions where session.phase.urgency > headline?.phase.urgency ?? -1 {
            headline = session
        }
        self.headline = headline
        let others = sessions.filter { $0.sessionID != headline?.sessionID }
        self.others = others
        let ownHelpers = headline.flatMap { helpers[$0.sessionID] } ?? []
        crew = ownHelpers.map(ClaudeCrewMember.init(helper:))
            + others.map { ClaudeCrewMember(session: $0, helperCount: helpers[$0.sessionID]?.count ?? 0) }
    }
}

/// Why the Progress pane has no session to show, and the one thing that changes it.
enum ClaudeProgressVacancy: Equatable {
    /// The "Claude Code status" setting is off, so nothing listens for hooks.
    case turnedOff
    /// The settings file has not been read yet; it is read as the pane appears.
    case checkingHooks
    case hooksMissing
    case hooksOutdated
    case hooksUnreadable
    /// Hooks are in place and no session is open.
    case noSessions

    init(isIntegrationEnabled: Bool, hooks: ClaudeHookInstaller.State) {
        guard isIntegrationEnabled else {
            self = .turnedOff
            return
        }
        switch hooks {
        case .unknown: self = .checkingHooks
        case .installed: self = .noSessions
        case .outdated: self = .hooksOutdated
        case .notInstalled: self = .hooksMissing
        case .unreadable: self = .hooksUnreadable
        }
    }

    /// The few words beside the name "Claude".
    var title: String {
        switch self {
        case .turnedOff: "Turned off"
        case .checkingHooks: "Checking hooks"
        case .hooksMissing: "Hooks not installed"
        case .hooksOutdated: "Hooks out of date"
        case .hooksUnreadable: "Settings unreadable"
        case .noSessions: "No sessions"
        }
    }

    var message: String {
        switch self {
        case .turnedOff:
            "Claude Code status is turned off. Turn it on to follow your sessions here."
        case .checkingHooks:
            "Looking for CoolNotch's hooks in Claude Code's settings..."
        case .hooksMissing:
            "Follow Claude Code from here: the running tool, permission requests, and finished turns."
        case .hooksOutdated:
            "CoolNotch's hooks in Claude Code are out of date, so sessions may not report in."
        case .hooksUnreadable:
            "Claude Code's settings file could not be read, so the hooks cannot be checked."
        case .noSessions:
            "No Claude Code sessions are open. Start one and its progress appears here."
        }
    }

    /// Every fix lives in the Claude settings pane; nil when there is nothing to fix.
    var actionTitle: String? {
        switch self {
        case .turnedOff, .hooksUnreadable: "Open Settings"
        case .hooksMissing: "Install Hooks"
        case .hooksOutdated: "Update Hooks"
        case .checkingHooks, .noSessions: nil
        }
    }
}
