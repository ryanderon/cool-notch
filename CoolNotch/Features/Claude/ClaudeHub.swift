import Foundation
import Observation
import OSLog

/// Everything CoolNotch knows about Claude: the Claude Code sessions reporting through hooks, and the chat.
@Observable
final class ClaudeHub {
    /// `~/Library/Application Support/CoolNotch/claude-hooks.sock`, short enough for a socket address.
    static let socketPath = AppIdentity.dataFolder
        .appending(path: "claude-hooks.sock")
        .path(percentEncoded: false)

    private(set) var sessions: [ClaudeCodeStatus] = []
    /// The subagents each session is running, by session.
    private(set) var helpers: [String: [ClaudeHelper]] = [:]
    /// Set when the hook socket could not be opened; shown in Settings because sessions cannot arrive.
    private(set) var listenerFailure: String?

    let credentials: ClaudeCredentials
    let chat: ClaudeChat
    let hooks = ClaudeHookInstaller(socketPath: ClaudeHub.socketPath)

    /// A session changed phase; the owner turns this into a live activity and a glow.
    @ObservationIgnored var sessionDidChange: ((ClaudeCodeStatus) -> Void)?
    /// A session ended and should no longer be shown.
    @ObservationIgnored var sessionDidEnd: ((String) -> Void)?

    /// How long a permission request can be answered from the notch before it is handed back to the
    /// terminal; nil means requests are never held and are answered in Claude Code only.
    @ObservationIgnored var answerWindow: Duration?

    @ObservationIgnored private var board = ClaudeSessionBoard()
    @ObservationIgnored private var socket: ClaudeHookSocket?
    /// The hook commands waiting for an answer, by session, each with the wait that hands it back.
    @ObservationIgnored private var pendingAnswers: [String: PendingAnswer] = [:]

    private struct PendingAnswer {
        let connection: ClaudeHookConnection
        let handBack: Task<Void, Never>
    }

    var isListening: Bool { socket != nil }

    init() {
        let credentials = ClaudeCredentials()
        self.credentials = credentials
        chat = ClaudeChat(credentials: credentials)
    }

    /// Opens the hook socket. It costs nothing while no hook fires and stays open until `stop()`.
    func start() {
        guard socket == nil else { return }
        let socket = ClaudeHookSocket(path: Self.socketPath) { [weak self] payload, connection in
            // Decoding happens here, on the socket's queue: a payload can be megabytes of tool output.
            let event = Result { try ClaudeHookEvent(payload: payload) }
            var awaitsAnswer = false
            if case .success(let decoded) = event {
                awaitsAnswer = decoded.awaitsAnswer
            }
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.receiveDecoded(event, from: awaitsAnswer ? connection : nil) }
            }
            return awaitsAnswer ? .answerPending : .finished
        }
        do {
            try FileManager.default.createDirectory(
                at: URL(fileURLWithPath: Self.socketPath).deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try socket.start()
            self.socket = socket
            listenerFailure = nil
            // Requests are only held for hooks that wait for the answer, which older installs do not.
            hooks.refresh()
        } catch {
            Logger.services.error("Claude hook socket did not open: \(String(describing: error), privacy: .public)")
            listenerFailure = "CoolNotch could not open its hook socket, so sessions cannot report in."
        }
    }

    /// Closes the socket and forgets every session: without hooks arriving, their status would only go stale.
    func stop() {
        handBackEveryRequest()
        socket?.stop()
        socket = nil
        forgetSessions()
    }

    /// A session whose terminal was killed never reports its end; this clears the list by hand.
    func forgetSessions() {
        handBackEveryRequest()
        board.removeAll()
        sessions = []
        helpers = [:]
    }

    /// What the notch should show after `sessionID` changed; nil means nothing new.
    /// When `sessionID` entered the step it is in now.
    func stepStart(of sessionID: String) -> Date? {
        board.stepStart(of: sessionID)
    }

    func activity(afterChangeTo sessionID: String) -> ClaudeCodeStatus? {
        board.activity(afterChangeTo: sessionID)
    }

    /// `connection` is the hook command still waiting for an answer to this event, if it is.
    func receive(_ event: ClaudeHookEvent, from connection: ClaudeHookConnection? = nil) {
        var event = event
        if connection == nil || answerWindow == nil || hooks.state != .installed {
            event.awaitsAnswer = false
        }
        let change = board.apply(event)
        if let connection {
            hold(connection, for: event.sessionID)
        }
        handBackSettledRequests()
        publish(change)
    }

    /// Answers the session's open permission request from the notch.
    func answer(_ sessionID: String, with decision: ClaudePermissionDecision) {
        guard let pending = pendingAnswers.removeValue(forKey: sessionID) else { return }
        pending.handBack.cancel()
        socket?.answer(pending.connection, with: decision.reply)
        publish(board.settlePermission(for: sessionID, with: decision))
    }

    private func publish(_ change: ClaudeSessionBoard.Change?) {
        guard let change else { return }
        sessions = board.sessions
        if helpers != board.helpers {
            helpers = board.helpers
        }
        switch change {
        case .updated(let status): sessionDidChange?(status)
        case .helpersChanged: break
        case .ended(let sessionID): sessionDidEnd?(sessionID)
        }
    }

    // MARK: Waiting hooks

    /// Keeps the hook waiting while its session can be answered here; otherwise lets it go at once.
    private func hold(_ connection: ClaudeHookConnection, for sessionID: String) {
        guard let answerWindow, board.status(of: sessionID)?.isAnswerable == true else {
            socket?.answer(connection, with: nil)
            return
        }
        handBack(sessionID)
        // Stop point: cancelled when the request is answered or settled, and it ends itself after the wait.
        let handBack = Task { [weak self] in
            do {
                try await Task.sleep(for: answerWindow)
            } catch {
                return
            }
            guard let self else { return }
            self.handBack(sessionID)
            self.publish(self.board.withdrawAnswer(for: sessionID))
        }
        pendingAnswers[sessionID] = PendingAnswer(connection: connection, handBack: handBack)
    }

    /// Lets the session's hook go without a decision, so Claude Code asks in the terminal as usual.
    private func handBack(_ sessionID: String) {
        guard let pending = pendingAnswers.removeValue(forKey: sessionID) else { return }
        pending.handBack.cancel()
        socket?.answer(pending.connection, with: nil)
    }

    /// A session that moved on (answered in the terminal, interrupted, ended) no longer needs its hook.
    private func handBackSettledRequests() {
        for sessionID in Array(pendingAnswers.keys) where board.status(of: sessionID)?.isAnswerable != true {
            handBack(sessionID)
        }
    }

    private func handBackEveryRequest() {
        Array(pendingAnswers.keys).forEach(handBack)
    }

    private func receiveDecoded(_ result: Result<ClaudeHookEvent, any Error>, from connection: ClaudeHookConnection?) {
        switch result {
        case .success(let event):
            receive(event, from: connection)
        case .failure(let error):
            // Never the payload itself: it can contain prompts and file contents.
            Logger.services.debug("Ignored a Claude hook payload: \(String(describing: error), privacy: .public)")
        }
    }
}
