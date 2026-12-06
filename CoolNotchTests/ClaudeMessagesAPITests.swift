import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct ClaudeMessagesAPITests {
    // MARK: Request

    private func request(for model: ClaudeChatModel) -> AnthropicMessageRequest {
        AnthropicMessageRequest(
            model: model.rawValue,
            system: "Be brief.",
            messages: [
                .init(role: .user, content: "hi"),
                .init(role: .assistant, content: "hello"),
                .init(role: .user, content: "\"quoted\"\nline")
            ],
            usesServerFallback: model.supportsServerFallback
        )
    }

    private func bodyObject(for model: ClaudeChatModel) throws -> [String: Any] {
        let object = try JSONSerialization.jsonObject(with: request(for: model).body())
        return try #require(object as? [String: Any])
    }

    @Test func bodyHasTheMessagesAPIShape() throws {
        let body = try bodyObject(for: .opus)

        #expect(body["model"] as? String == "claude-opus-5-5")
        #expect(body["max_tokens"] as? Int == 64_000)
        #expect(body["stream"] as? Bool == true)
        #expect(body["system"] as? String == "Be brief.")
        #expect(body["output_config"] as? [String: String] == ["effort": "low"])
        #expect(body["fallbacks"] as? String == "default")
        #expect(body["messages"] as? [[String: String]] == [
            ["role": "user", "content": "hi"],
            ["role": "assistant", "content": "hello"],
            ["role": "user", "content": "\"quoted\"\nline"]
        ])
    }

    @Test func bodySendsNothingTheCurrentModelsReject() throws {
        let body = try bodyObject(for: .opus)

        #expect(Set(body.keys) == ["model", "max_tokens", "stream", "system", "messages", "output_config", "fallbacks"])
    }

    @Test func modelWithoutServerFallbackSendsNeitherParameterNorBeta() throws {
        let haiku = request(for: .haiku)

        #expect(try bodyObject(for: .haiku)["fallbacks"] == nil)
        #expect(haiku.betaHeader == nil)
        #expect(try haiku.urlRequest(apiKey: "k").value(forHTTPHeaderField: "anthropic-beta") == nil)
    }

    @Test func urlRequestCarriesEndpointAndHeaders() throws {
        let urlRequest = try request(for: .opus).urlRequest(apiKey: "test-key")

        #expect(urlRequest.url?.absoluteString == "https://api.anthropic.com/v1/messages")
        #expect(urlRequest.httpMethod == "POST")
        #expect(urlRequest.value(forHTTPHeaderField: "x-api-key") == "test-key")
        #expect(urlRequest.value(forHTTPHeaderField: "anthropic-version") == "2026-10-21")
        #expect(urlRequest.value(forHTTPHeaderField: "anthropic-beta") == "server-side-fallback-2026-07-01")
        #expect(urlRequest.value(forHTTPHeaderField: "content-type") == "application/json")
        #expect(urlRequest.httpBody == (try request(for: .opus).body()))
    }

    @Test func modelIdentifiersAreTheCurrentOnes() {
        #expect(ClaudeChatModel.allCases.map(\.rawValue) == [
            "claude-opus-5-5", "claude-sonnet-5-5", "claude-haiku-5-5", "claude-fable-5-2"
        ])
        #expect(ClaudeChatModel.allCases.filter(\.supportsServerFallback) == [.opus, .sonnet, .fable])
    }

    // MARK: Errors

    @Test func apiErrorReadsTheErrorObject() {
        let body = Data(#"{"type":"error","error":{"type":"authentication_error","message":"invalid x-api-key"}}"#.utf8)

        #expect(AnthropicMessagesClient.apiError(status: 401, body: body)
            == .api(status: 401, kind: "authentication_error", message: "invalid x-api-key"))
    }

    @Test func apiErrorFallsBackToTheStatusWhenTheBodyIsNotJSON() {
        let error = AnthropicMessagesClient.apiError(status: 502, body: Data("<html>Bad Gateway</html>".utf8))

        #expect(error == .api(status: 502, kind: nil, message: HTTPURLResponse.localizedString(forStatusCode: 502)))
    }

    @Test func classifyTellsCancellationFromNetworkTrouble() {
        #expect(AnthropicMessagesClient.classify(CancellationError()) == .cancelled)
        #expect(AnthropicMessagesClient.classify(URLError(.cancelled)) == .cancelled)
        #expect(AnthropicMessagesClient.classify(AnthropicError.missingAPIKey) == .missingAPIKey)
        #expect(AnthropicMessagesClient.classify(URLError(.notConnectedToInternet))
            == .network(URLError(.notConnectedToInternet).localizedDescription))
    }

    @Test func failuresAreExplainedByWhatTheUserCanDo() {
        func failure(_ status: Int, _ kind: String) -> ClaudeChatFailure? {
            ClaudeChatFailure(AnthropicError.api(status: status, kind: kind, message: "bad"))
        }

        #expect(ClaudeChatFailure(AnthropicError.missingAPIKey) == .missingKey)
        #expect(failure(401, "authentication_error") == .rejectedKey)
        #expect(failure(429, "rate_limit_error") == .rateLimited)
        #expect(failure(529, "overloaded_error") == .overloaded)
        #expect(failure(400, "invalid_request_error") == .api(status: 400, message: "bad"))
        #expect(ClaudeChatFailure(AnthropicError.streamFailed(kind: "overloaded_error", message: "x")) == .overloaded)
        #expect(ClaudeChatFailure(URLError(.timedOut)) == .offline(URLError(.timedOut).localizedDescription))
        #expect(ClaudeChatFailure(KeychainError.unreadableSecret) == .keychain("The saved item is not a text key."))
        #expect(ClaudeChatFailure(AnthropicError.cancelled) == nil)
        #expect(ClaudeChatFailure(CancellationError()) == nil)
    }

    @Test func onlyRefusalAndLengthLimitAreIncompleteStops() {
        #expect(ClaudeChatFailure(stopReason: "refusal") == .declined)
        #expect(ClaudeChatFailure(stopReason: "max_tokens") == .cutOff)
        #expect(ClaudeChatFailure(stopReason: "end_turn") == nil)
        #expect(ClaudeChatFailure(stopReason: "stop_sequence") == nil)
    }

    @Test func keyProblemsPointToSettings() {
        #expect(ClaudeChatFailure.missingKey.isFixedInSettings)
        #expect(ClaudeChatFailure.rejectedKey.isFixedInSettings)
        #expect(!ClaudeChatFailure.overloaded.isFixedInSettings)
        #expect(ClaudeChatFailure.api(status: 400, message: "bad").message == "The API returned error 400: bad")
    }
}
