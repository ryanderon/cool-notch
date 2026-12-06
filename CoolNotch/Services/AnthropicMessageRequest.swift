import Foundation

/// One streaming call to the Messages API (`POST /v1/messages`), as a plain text conversation.
nonisolated struct AnthropicMessageRequest: Equatable, Sendable {
    enum Role: String, Encodable, Sendable {
        case user
        case assistant
    }

    struct Message: Encodable, Equatable, Sendable {
        let role: Role
        let content: String
    }

    static let apiVersion = "2026-10-21"
    /// Beta that lets the API retry a request the model's safety classifiers declined on another model.
    static let serverFallbackBeta = "server-side-fallback-2026-07-01"
    /// A ceiling the model is never expected to reach in a notch-sized chat; it only bounds a runaway reply.
    /// It also covers the model's thinking, so a small value would cut answers off mid-sentence.
    static let maximumOutputTokens = 64_000
    /// The lowest effort level: a quick companion answer matters more here than deep reasoning.
    static let effort = "low"

    let model: String
    let system: String
    let messages: [Message]
    /// Not every model has a server-side fallback; sending the parameter to one that lacks it is an error.
    let usesServerFallback: Bool

    var betaHeader: String? {
        usesServerFallback ? Self.serverFallbackBeta : nil
    }

    /// `thinking` is deliberately absent: the current models run adaptive thinking when it is omitted, and
    /// several of them reject every other explicit setting.
    func body() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(Body(
            model: model,
            maxTokens: Self.maximumOutputTokens,
            stream: true,
            system: system,
            messages: messages,
            outputConfig: OutputConfig(effort: Self.effort),
            fallbacks: usesServerFallback ? "default" : nil
        ))
    }

    func urlRequest(apiKey: String) throws -> URLRequest {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "api.anthropic.com"
        components.path = "/v1/messages"
        guard let url = components.url else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = try body()
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue(Self.apiVersion, forHTTPHeaderField: "anthropic-version")
        if let betaHeader {
            request.setValue(betaHeader, forHTTPHeaderField: "anthropic-beta")
        }
        return request
    }

    private struct OutputConfig: Encodable {
        let effort: String
    }

    private struct Body: Encodable {
        let model: String
        let maxTokens: Int
        let stream: Bool
        let system: String
        let messages: [Message]
        let outputConfig: OutputConfig
        let fallbacks: String?

        enum CodingKeys: String, CodingKey {
            case model
            case maxTokens = "max_tokens"
            case stream
            case system
            case messages
            case outputConfig = "output_config"
            case fallbacks
        }
    }
}
