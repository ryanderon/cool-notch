import Foundation

nonisolated struct ServerSentEvent: Equatable, Sendable {
    let name: String?
    let data: String
}

/// Incremental parser for the `text/event-stream` format. Bytes go in one at a time because the response is
/// consumed as a byte stream: `URLSession.AsyncBytes.lines` drops the blank lines that end each event.
nonisolated struct ServerSentEventParser {
    private var line: [UInt8] = []
    private var name: String?
    private var dataLines: [String] = []

    /// Returns an event when `byte` completes one (the blank line after its fields).
    mutating func consume(_ byte: UInt8) -> ServerSentEvent? {
        guard byte == UInt8(ascii: "\n") else {
            line.append(byte)
            return nil
        }
        if line.last == UInt8(ascii: "\r") {
            line.removeLast()
        }
        let completed = String(decoding: line, as: UTF8.self)
        line.removeAll(keepingCapacity: true)
        return completed.isEmpty ? dispatch() : store(completed)
    }

    private mutating func store(_ line: String) -> ServerSentEvent? {
        // A line starting with a colon is a comment, which servers send as a keep-alive.
        guard !line.hasPrefix(":") else { return nil }
        let parts = line.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        var value = parts.count > 1 ? String(parts[1]) : ""
        if value.hasPrefix(" ") {
            value.removeFirst()
        }
        switch parts[0] {
        case "event": name = value
        case "data": dataLines.append(value)
        default: break
        }
        return nil
    }

    private mutating func dispatch() -> ServerSentEvent? {
        defer {
            name = nil
            dataLines.removeAll()
        }
        guard !dataLines.isEmpty else { return nil }
        return ServerSentEvent(name: name, data: dataLines.joined(separator: "\n"))
    }
}

/// The parts of a Messages API stream the chat acts on. The stream carries more (`message_start`, `ping`,
/// block boundaries, signatures); those are skipped.
nonisolated enum AnthropicStreamEvent: Equatable, Sendable {
    /// The model began a thinking block. Its content is not streamed by default, so this is a pause.
    case thinkingStarted
    case text(String)
    /// `stop_reason` of the finished message: `end_turn`, `max_tokens`, `refusal`, ...
    case stopped(reason: String)

    /// Returns nil for an event the chat has no use for. An `error` event sent inside an already open
    /// stream (such as `overloaded_error`) is thrown as `AnthropicError.streamFailed`.
    static func decode(_ event: ServerSentEvent) throws -> AnthropicStreamEvent? {
        let payload = try Payload(json: event.data)
        switch payload.type {
        case "content_block_start":
            return payload.contentBlock?.type == "thinking" ? .thinkingStarted : nil
        case "content_block_delta":
            guard payload.delta?.type == "text_delta", let text = payload.delta?.text else { return nil }
            return .text(text)
        case "message_delta":
            return payload.delta?.stopReason.map { .stopped(reason: $0) }
        case "error":
            throw AnthropicError.streamFailed(
                kind: payload.error?.type ?? "error",
                message: payload.error?.message ?? ""
            )
        default:
            return nil
        }
    }

    private struct Payload: Decodable {
        let type: String
        let contentBlock: ContentBlock?
        let delta: Delta?
        let error: AnthropicErrorBody.Detail?

        enum CodingKeys: String, CodingKey {
            case type
            case contentBlock = "content_block"
            case delta
            case error
        }

        init(json: String) throws {
            do {
                self = try JSONDecoder().decode(Payload.self, from: Data(json.utf8))
            } catch {
                throw AnthropicError.unreadableResponse
            }
        }
    }

    private struct ContentBlock: Decodable {
        let type: String
    }

    private struct Delta: Decodable {
        let type: String?
        let text: String?
        let stopReason: String?

        enum CodingKeys: String, CodingKey {
            case type
            case text
            case stopReason = "stop_reason"
        }
    }
}

/// The body of a failed request: `{"type": "error", "error": {"type": "...", "message": "..."}}`.
nonisolated struct AnthropicErrorBody: Decodable {
    struct Detail: Decodable {
        let type: String
        let message: String
    }

    let error: Detail
}
