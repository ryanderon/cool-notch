import Foundation
import Observation

/// The nook chat: one in-memory conversation with Claude. Nothing is written to disk, and the network is
/// touched only between `send` and the end of the reply.
@Observable
final class ClaudeChat {
    enum Activity: Equatable {
        case idle
        /// The request is on its way and nothing has come back yet.
        case sending
        case thinking
        case writing
    }

    /// Frozen for the whole conversation: the reply area is a few lines tall, so answers must be short.
    private static let systemPrompt = """
        You are Claude, answering inside CoolNotch, a small panel under the notch of a Mac. Your reply is shown \
        in a transcript about 280 points wide and a few lines tall. Answer directly in plain text, in a few \
        short sentences. Use no Markdown headings, tables, or bullet lists unless the user asks for them.
        """

    private(set) var transcript = ClaudeTranscript()
    private(set) var activity: Activity = .idle
    private(set) var failure: ClaudeChatFailure?
    /// Kept here rather than in the view, so a half-typed question survives closing the nook.
    var draft = ""

    var isReplying: Bool { activity != .idle }

    @ObservationIgnored private let credentials: ClaudeCredentials
    /// Created with the first message, so an unused chat never sets up a URL session.
    @ObservationIgnored private lazy var client = AnthropicMessagesClient()
    @ObservationIgnored private var reply: Task<Void, Never>?

    init(credentials: ClaudeCredentials) {
        self.credentials = credentials
    }

    func send(using model: ClaudeChatModel) {
        let question = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !isReplying else { return }
        draft = ""
        failure = nil
        transcript.ask(question)
        activity = .sending
        reply = Task { [weak self] in await self?.streamReply(using: model) }
    }

    /// Ends the reply where it is; the text received so far stays in the transcript.
    func stop() {
        reply?.cancel()
    }

    func startNewConversation() {
        stop()
        transcript.removeAll()
        failure = nil
    }

    private func streamReply(using model: ClaudeChatModel) async {
        do {
            let request = AnthropicMessageRequest(
                model: model.rawValue,
                system: Self.systemPrompt,
                messages: transcript.requestMessages,
                usesServerFallback: model.supportsServerFallback
            )
            for try await event in client.events(for: request, apiKey: try await credentials.apiKey()) {
                receive(event)
            }
        } catch {
            failure = ClaudeChatFailure(error)
        }
        restoreUnansweredQuestion()
        activity = .idle
        reply = nil
    }

    private func receive(_ event: AnthropicStreamEvent) {
        switch event {
        case .thinkingStarted:
            activity = .thinking
        case .text(let text):
            activity = .writing
            transcript.appendToReply(text)
        case .stopped(let reason):
            failure = ClaudeChatFailure(stopReason: reason)
            if failure == .declined {
                transcript.withdrawReply()
            }
        }
    }

    /// A question that got no reply goes back into the input field, ready to be sent again.
    private func restoreUnansweredQuestion() {
        guard let question = transcript.unansweredQuestion else { return }
        transcript.withdrawUnansweredQuestion()
        if draft.isEmpty {
            draft = question
        }
    }
}
