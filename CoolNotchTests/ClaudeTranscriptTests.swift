import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct ClaudeTranscriptTests {
    @Test func streamedTextGrowsOneReplyPerQuestion() {
        var transcript = ClaudeTranscript()

        transcript.ask("hi")
        transcript.appendToReply("Hel")
        transcript.appendToReply("")
        transcript.appendToReply("lo")
        transcript.ask("more")
        transcript.appendToReply("Sure")

        #expect(transcript.turns.map(\.speaker) == [.user, .claude, .user, .claude])
        #expect(transcript.turns.map(\.text) == ["hi", "Hello", "more", "Sure"])
        #expect(Set(transcript.turns.map(\.id)).count == 4)
    }

    @Test func requestMessagesAlternateRoles() {
        var transcript = ClaudeTranscript()
        transcript.ask("hi")
        transcript.appendToReply("Hello")
        transcript.ask("more")

        #expect(transcript.requestMessages == [
            .init(role: .user, content: "hi"),
            .init(role: .assistant, content: "Hello"),
            .init(role: .user, content: "more")
        ])
    }

    @Test func questionWithoutAReplyIsUnansweredAndCanBeWithdrawn() {
        var transcript = ClaudeTranscript()
        transcript.ask("hi")
        transcript.appendToReply("Hello")
        transcript.ask("more")
        #expect(transcript.unansweredQuestion == "more")

        transcript.withdrawUnansweredQuestion()

        #expect(transcript.unansweredQuestion == nil)
        #expect(transcript.turns.map(\.text) == ["hi", "Hello"])
    }

    @Test func withdrawingDoesNothingOnceTheReplyHasStarted() {
        var transcript = ClaudeTranscript()
        transcript.ask("hi")
        transcript.appendToReply("Hello")

        transcript.withdrawUnansweredQuestion()

        #expect(transcript.turns.count == 2)
    }

    @Test func declinedReplyIsDroppedLeavingItsQuestionUnanswered() {
        var transcript = ClaudeTranscript()
        transcript.ask("hi")
        transcript.appendToReply("partial")

        transcript.withdrawReply()

        #expect(transcript.unansweredQuestion == "hi")
        transcript.withdrawReply()
        #expect(transcript.turns.count == 1)
    }

    @Test func removeAllStartsOver() {
        var transcript = ClaudeTranscript()
        transcript.ask("hi")

        transcript.removeAll()

        #expect(transcript.isEmpty)
        #expect(transcript.requestMessages.isEmpty)
    }
}
