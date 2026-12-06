import Foundation

nonisolated enum AnthropicError: Error, Equatable {
    case missingAPIKey
    /// The API answered with an HTTP error; `kind` is its error type, such as `authentication_error`.
    case api(status: Int, kind: String?, message: String)
    /// The stream opened and then reported an error, such as `overloaded_error`.
    case streamFailed(kind: String, message: String)
    case network(String)
    case cancelled
    /// The response was not what the Messages API documents.
    case unreadableResponse
}

/// Streams one Messages API reply over server-sent events. The network is touched only inside
/// `events(for:apiKey:)`, and only for as long as the returned stream is being read.
nonisolated struct AnthropicMessagesClient: Sendable {
    /// An error body is a short JSON object; reading stops here if a proxy answers with a whole web page.
    private static let maximumErrorBodyBytes = 64 * 1024

    private let session: URLSession

    /// Ephemeral, so no cookie, cache, or credential store on disk is involved.
    init(session: URLSession = URLSession(configuration: .ephemeral)) {
        self.session = session
    }

    /// Stop point: the request is cancelled as soon as the consumer stops reading or cancels its task.
    func events(
        for request: AnthropicMessageRequest,
        apiKey: String
    ) -> AsyncThrowingStream<AnthropicStreamEvent, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await forwardEvents(of: request.urlRequest(apiKey: apiKey), to: continuation)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: Self.classify(error))
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    @concurrent
    private func forwardEvents(
        of request: URLRequest,
        to continuation: AsyncThrowingStream<AnthropicStreamEvent, any Error>.Continuation
    ) async throws {
        let (bytes, response) = try await session.bytes(for: request)
        guard let response = response as? HTTPURLResponse else { throw AnthropicError.unreadableResponse }
        guard response.statusCode == 200 else {
            throw Self.apiError(status: response.statusCode, body: try await Self.errorBody(from: bytes))
        }
        var parser = ServerSentEventParser()
        for try await byte in bytes {
            guard let serverEvent = parser.consume(byte),
                  let event = try AnthropicStreamEvent.decode(serverEvent) else { continue }
            continuation.yield(event)
        }
    }

    private static func errorBody(from bytes: URLSession.AsyncBytes) async throws -> Data {
        var body = Data()
        for try await byte in bytes {
            body.append(byte)
            if body.count >= maximumErrorBodyBytes { break }
        }
        return body
    }

    /// Falls back to the status line's wording when the body is not the API's error object.
    static func apiError(status: Int, body: Data) -> AnthropicError {
        do {
            let detail = try JSONDecoder().decode(AnthropicErrorBody.self, from: body).error
            return .api(status: status, kind: detail.type, message: detail.message)
        } catch {
            return .api(status: status, kind: nil, message: HTTPURLResponse.localizedString(forStatusCode: status))
        }
    }

    static func classify(_ error: any Error) -> AnthropicError {
        if let error = error as? AnthropicError { return error }
        if error is CancellationError { return .cancelled }
        if let error = error as? URLError {
            return error.code == .cancelled ? .cancelled : .network(error.localizedDescription)
        }
        return .network(error.localizedDescription)
    }
}
