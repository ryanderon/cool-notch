import Foundation

/// The conversation shown in the nook chat, and the rules that keep it a valid request: turns alternate
/// between the user and Claude, and only text is sent back, which leaves nothing for the API's check on
/// replayed thinking blocks to object to.
struct ClaudeTranscript: Equatable {
    struct Turn: Identifiable, Equatable {
        enum Speaker: Equatable {
            case user
            case claude
        }

        let id: Int
        let speaker: Speaker
        var text: String
    }

    private(set) var turns: [Turn] = []
    private var nextID = 0

    var isEmpty: Bool { turns.isEmpty }

    /// A question whose reply has not produced any text yet.
    var unansweredQuestion: String? {
        guard let last = turns.last, last.speaker == .user else { return nil }
        return last.text
    }

    var requestMessages: [AnthropicMessageRequest.Message] {
        turns.map { turn in
            AnthropicMessageRequest.Message(role: turn.speaker == .user ? .user : .assistant, content: turn.text)
        }
    }

    mutating func ask(_ question: String) {
        append(Turn(id: nextID, speaker: .user, text: question))
    }

    /// Streamed text extends Claude's current turn, starting one after a question.
    mutating func appendToReply(_ text: String) {
        guard !text.isEmpty else { return }
        if let last = turns.indices.last, turns[last].speaker == .claude {
            turns[last].text += text
        } else {
            append(Turn(id: nextID, speaker: .claude, text: text))
        }
    }

    /// A reply that never started leaves a question nobody answered; sending the next one after it would put
    /// two user turns in a row.
    mutating func withdrawUnansweredQuestion() {
        guard unansweredQuestion != nil else { return }
        turns.removeLast()
    }

    /// A reply the API declined part-way is not an answer; what arrived of it is dropped.
    mutating func withdrawReply() {
        guard turns.last?.speaker == .claude else { return }
        turns.removeLast()
    }

    mutating func removeAll() {
        turns.removeAll()
    }

    private mutating func append(_ turn: Turn) {
        turns.append(turn)
        nextID += 1
    }
}
