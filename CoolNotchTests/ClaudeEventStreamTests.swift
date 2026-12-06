import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct ClaudeEventStreamTests {
    // MARK: Server-sent events

    private func events(in stream: String) -> [ServerSentEvent] {
        var parser = ServerSentEventParser()
        return stream.utf8.compactMap { parser.consume($0) }
    }

    @Test func parsesEventsSeparatedByBlankLines() {
        let stream = """
            event: message_start
            data: {"type":"message_start"}

            event: ping
            data: {"type":"ping"}


            """

        #expect(events(in: stream) == [
            ServerSentEvent(name: "message_start", data: #"{"type":"message_start"}"#),
            ServerSentEvent(name: "ping", data: #"{"type":"ping"}"#)
        ])
    }

    @Test func eventIsOnlyCompleteAtItsBlankLine() {
        #expect(events(in: "event: a\ndata: 1\n").isEmpty)
        #expect(events(in: "event: a\ndata: 1\n\n") == [ServerSentEvent(name: "a", data: "1")])
    }

    @Test func acceptsCarriageReturnLineEndings() {
        #expect(events(in: "event: a\r\ndata: 1\r\n\r\n") == [ServerSentEvent(name: "a", data: "1")])
    }

    @Test func joinsMultipleDataLinesAndKeepsColonsInValues() {
        #expect(events(in: "data: a:b\ndata:  c\n\n") == [ServerSentEvent(name: nil, data: "a:b\n c")])
    }

    @Test func skipsCommentsUnknownFieldsAndEventsWithoutData() {
        let stream = ": keep-alive\nid: 7\nretry: 100\nevent: empty\n\nevent: real\ndata: x\n\n"

        #expect(events(in: stream) == [ServerSentEvent(name: "real", data: "x")])
    }

    @Test func eventNameDoesNotLeakIntoTheNextEvent() {
        #expect(events(in: "event: a\ndata: 1\n\ndata: 2\n\n").map(\.name) == ["a", nil])
    }

    // MARK: Stream events

    private func decode(_ json: String) throws -> AnthropicStreamEvent? {
        try AnthropicStreamEvent.decode(ServerSentEvent(name: nil, data: json))
    }

    @Test func textDeltaCarriesItsText() throws {
        let json = #"{"type":"content_block_delta","index":1,"delta":{"type":"text_delta","text":"Hello"}}"#

        #expect(try decode(json) == .text("Hello"))
    }

    @Test func thinkingBlockStartIsReportedButTextBlockStartIsNot() throws {
        let thinking = #"{"type":"content_block_start","index":0,"content_block":{"type":"thinking","thinking":""}}"#
        let text = #"{"type":"content_block_start","index":1,"content_block":{"type":"text","text":""}}"#

        #expect(try decode(thinking) == .thinkingStarted)
        #expect(try decode(text) == nil)
    }

    @Test func messageDeltaCarriesTheStopReason() throws {
        let json = #"{"type":"message_delta","delta":{"stop_reason":"end_turn"},"usage":{"output_tokens":12}}"#

        #expect(try decode(json) == .stopped(reason: "end_turn"))
    }

    @Test(arguments: [
        #"{"type":"message_start","message":{"id":"msg_1","type":"message","model":"claude-opus-5-5"}}"#,
        #"{"type":"ping"}"#,
        #"{"type":"content_block_stop","index":0}"#,
        #"{"type":"message_stop"}"#,
        #"{"type":"content_block_delta","index":0,"delta":{"type":"thinking_delta","thinking":"hm"}}"#,
        #"{"type":"content_block_delta","index":0,"delta":{"type":"signature_delta","signature":"abc"}}"#,
        #"{"type":"content_block_start","index":0,"content_block":{"type":"fallback"}}"#,
        #"{"type":"message_delta","delta":{},"usage":{"output_tokens":1}}"#,
        #"{"type":"something_new","payload":1}"#
    ])
    func eventsTheChatDoesNotUseDecodeToNil(json: String) throws {
        #expect(try decode(json) == nil)
    }

    @Test func errorEventInsideTheStreamIsThrown() {
        let json = #"{"type":"error","error":{"type":"overloaded_error","message":"Overloaded"}}"#

        #expect(throws: AnthropicError.streamFailed(kind: "overloaded_error", message: "Overloaded")) {
            try decode(json)
        }
    }

    @Test func unreadableEventIsThrown() {
        #expect(throws: AnthropicError.unreadableResponse) {
            try decode("<html>")
        }
    }
}
