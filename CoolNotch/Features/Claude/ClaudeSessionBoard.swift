import Foundation

/// Pure bookkeeping of the open Claude Code sessions: hook events go in, each session's status comes out.
struct ClaudeSessionBoard: Equatable {
    enum Change: Equatable {
        case updated(ClaudeCodeStatus)
        /// Only the session's subagents changed; what the session itself is doing did not.
        case helpersChanged(sessionID: String)
        case ended(sessionID: String)
    }

    /// In the order the sessions were first seen, so rows in the list never jump around.
    private(set) var sessions: [ClaudeCodeStatus] = []
    /// Higher means changed more recently; breaks ties between sessions in the same phase.
    private var recency: [String: Int] = [:]
    private var changeCount = 0
    /// When each session entered its current step, so the tab can show how long a tool has been running.
    private var stepStarts: [String: Date] = [:]
    /// The subagents each session is running, in the order they were started.
    private(set) var helpers: [String: [ClaudeHelper]] = [:]
    /// Who a session's open permission prompt belongs to: a subagent's id, or nil inside for the session
    /// itself. Only that party's next tool event means the prompt was answered.
    private var permissionAskers: [String: String?] = [:]

    /// Returns nil when the event changes nothing the user can see.
    mutating func apply(_ event: ClaudeHookEvent, at date: Date = Date()) -> Change? {
        if event.kind == .sessionEnded {
            return remove(event.sessionID)
        }
        let helpersBefore = helpers[event.sessionID]
        updateHelpers(for: event)
        if let status = status(after: event) {
            store(status)
            stepStarts[status.sessionID] = date
            return .updated(status)
        }
        return helpers[event.sessionID] == helpersBefore ? nil : .helpersChanged(sessionID: event.sessionID)
    }

    /// The hook that was waiting for an answer has gone (answered here, or its time ran out); the prompt
    /// itself may still be open in the terminal.
    mutating func withdrawAnswer(for sessionID: String) -> Change? {
        guard let current = sessions.first(where: { $0.sessionID == sessionID }), current.isAnswerable else {
            return nil
        }
        let status = ClaudeCodeStatus(
            sessionID: current.sessionID, projectName: current.projectName, phase: current.phase,
            detail: current.detail, subject: current.subject
        )
        store(status)
        return .updated(status)
    }

    /// The prompt was answered from the notch. No hook reports that, so the step moves on here: an allowed
    /// tool is running, and after a refusal Claude is thinking again.
    mutating func settlePermission(
        for sessionID: String,
        with decision: ClaudePermissionDecision,
        at date: Date = Date()
    ) -> Change? {
        guard let current = status(of: sessionID), current.phase == .needsPermission else { return nil }
        let isRunning = decision == .allow
        let status = ClaudeCodeStatus(
            sessionID: current.sessionID, projectName: current.projectName, phase: .working,
            detail: isRunning ? current.detail : nil, subject: isRunning ? current.subject : nil
        )
        permissionAskers[sessionID] = nil
        store(status)
        stepStarts[sessionID] = date
        return .updated(status)
    }

    mutating func removeAll() {
        sessions.removeAll()
        recency.removeAll()
        stepStarts.removeAll()
        helpers.removeAll()
        permissionAskers.removeAll()
    }

    func status(of sessionID: String) -> ClaudeCodeStatus? {
        sessions.first { $0.sessionID == sessionID }
    }

    func stepStart(of sessionID: String) -> Date? {
        stepStarts[sessionID]
    }

    /// needsPermission > waitingForInput > working > finished > idle; the most recently changed session wins a tie.
    var mostUrgent: ClaudeCodeStatus? {
        Self.mostUrgent(among: sessions, recency: recency)
    }

    /// What the notch shows after `sessionID` changed. A lasting state (working, needs permission) always
    /// competes; a momentary one (finished, waiting) competes only when it just happened. Without that rule a
    /// session left waiting since the morning would hide another one that is working right now.
    func activity(afterChangeTo sessionID: String) -> ClaudeCodeStatus? {
        let candidates = sessions.filter { $0.phase.isOngoing || $0.sessionID == sessionID }
        guard let choice = Self.mostUrgent(among: candidates, recency: recency), choice.phase != .idle else {
            return nil
        }
        return choice
    }

    private static func mostUrgent(among sessions: [ClaudeCodeStatus], recency: [String: Int]) -> ClaudeCodeStatus? {
        sessions.max { first, second in
            if first.phase.urgency != second.phase.urgency {
                return first.phase.urgency < second.phase.urgency
            }
            return recency[first.sessionID, default: 0] < recency[second.sessionID, default: 0]
        }
    }

    private mutating func store(_ status: ClaudeCodeStatus) {
        changeCount += 1
        recency[status.sessionID] = changeCount
        if let index = sessions.firstIndex(where: { $0.sessionID == status.sessionID }) {
            sessions[index] = status
        } else {
            sessions.append(status)
        }
    }

    private mutating func remove(_ sessionID: String) -> Change? {
        guard let index = sessions.firstIndex(where: { $0.sessionID == sessionID }) else { return nil }
        sessions.remove(at: index)
        recency[sessionID] = nil
        stepStarts[sessionID] = nil
        helpers[sessionID] = nil
        permissionAskers[sessionID] = nil
        return .ended(sessionID: sessionID)
    }

    // MARK: Status

    /// The session's status after `event`; nil when the event leaves it as it is.
    private mutating func status(after event: ClaudeHookEvent) -> ClaudeCodeStatus? {
        let current = status(of: event.sessionID)
        guard !isBystanderEvent(event, current: current),
              let phase = Self.phase(after: event.kind, from: current?.phase) else { return nil }
        let isOwnStep = event.helper == nil || event.kind.isPermissionRequest
        let status = ClaudeCodeStatus(
            sessionID: event.sessionID,
            projectName: Self.projectName(for: event.workingDirectory) ?? current?.projectName ?? "Claude Code",
            phase: phase,
            // A subagent's tools are shown on the subagent; the session keeps its own step.
            detail: isOwnStep ? Self.detail(after: event.kind, current: current) : current?.activeTool,
            subject: isOwnStep ? Self.subject(after: event, current: current) : current?.subject,
            isAnswerable: Self.isAnswerable(after: event, current: current)
        )
        if event.kind.isPermissionRequest, event.awaitsAnswer || current?.phase != .needsPermission {
            permissionAskers[event.sessionID] = .some(event.helper?.id)
        } else if phase != .needsPermission {
            permissionAskers[event.sessionID] = nil
        }
        return status == current ? nil : status
    }

    /// While a prompt is open, tool events from anyone but the party that asked say nothing about it:
    /// subagents working side by side keep running tools while one of them waits for permission.
    private func isBystanderEvent(_ event: ClaudeHookEvent, current: ClaudeCodeStatus?) -> Bool {
        guard current?.phase == .needsPermission, event.kind.isToolStep,
              let asker = permissionAskers[event.sessionID] else { return false }
        return asker != event.helper?.id
    }

    private static func subject(after event: ClaudeHookEvent, current: ClaudeCodeStatus?) -> String? {
        switch event.kind {
        case .toolStarted: event.toolSubject
        // The permission notification repeats the prompt without its details.
        case .permissionRequested(let tool): tool == nil ? current?.subject : event.toolSubject
        default: nil
        }
    }

    private static func isAnswerable(after event: ClaudeHookEvent, current: ClaudeCodeStatus?) -> Bool {
        guard case .permissionRequested(let tool) = event.kind else { return false }
        if event.awaitsAnswer { return true }
        return tool == nil && current?.phase == .needsPermission && current?.isAnswerable == true
    }

    // MARK: Subagents

    private mutating func updateHelpers(for event: ClaudeHookEvent) {
        if event.kind == .turnFailed {
            helpers[event.sessionID] = nil
            return
        }
        guard let identity = event.helper else { return }
        var crew = helpers[event.sessionID] ?? []
        let index = crew.firstIndex { $0.id == identity.id }
        switch (event.kind, index) {
        case (.helperFinished, let index?): crew.remove(at: index)
        case (.helperFinished, nil): return
        case (.toolStarted(let tool), let index?): crew[index].tool = tool
        case (.toolFinished, let index?): crew[index].tool = nil
        // Hooks installed while a subagent was already running: its first tool event introduces it.
        case (.toolStarted(let tool), nil): crew.append(ClaudeHelper(id: identity.id, type: identity.type, tool: tool))
        case (_, nil): crew.append(ClaudeHelper(id: identity.id, type: identity.type, tool: nil))
        case (_, _?): return
        }
        helpers[event.sessionID] = crew.isEmpty ? nil : crew
    }

    /// The phase a hook leads to; nil means the event says nothing new about this session.
    private static func phase(
        after kind: ClaudeHookEvent.Kind,
        from current: ClaudeCodeStatus.Phase?
    ) -> ClaudeCodeStatus.Phase? {
        switch kind {
        // A session also "starts" again after a resume or a compaction; that must not reset what it is doing.
        case .sessionStarted: current == nil ? .idle : nil
        case .promptSubmitted, .toolStarted, .toolFinished: .working
        // A subagent coming or going happens inside a turn that is already running.
        case .helperStarted, .helperFinished: current == nil ? .working : nil
        case .permissionRequested: .needsPermission
        // Claude Code reports an idle prompt for a session nobody has typed into yet; that is not news.
        case .inputRequested: current == .idle ? nil : .waitingForInput
        case .turnFailed: .waitingForInput
        case .turnFinished: .finished
        case .sessionEnded: nil
        }
    }

    private static func detail(after kind: ClaudeHookEvent.Kind, current: ClaudeCodeStatus?) -> String? {
        switch kind {
        case .toolStarted(let tool): tool
        // Between two tools the session is thinking; naming the finished tool would say it is still running.
        case .toolFinished: nil
        // The permission notification names no tool; the request that came just before it did.
        case .permissionRequested(let tool): tool ?? current?.detail
        default: nil
        }
    }

    private static func projectName(for workingDirectory: String?) -> String? {
        guard let workingDirectory, !workingDirectory.isEmpty else { return nil }
        let name = URL(fileURLWithPath: workingDirectory).lastPathComponent
        return name.isEmpty || name == "/" ? nil : name
    }
}

private extension ClaudeHookEvent.Kind {
    var isPermissionRequest: Bool {
        if case .permissionRequested = self { return true }
        return false
    }

    var isToolStep: Bool {
        switch self {
        case .toolStarted, .toolFinished: true
        default: false
        }
    }
}
