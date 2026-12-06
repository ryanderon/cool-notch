import Foundation

/// What went wrong with a chat reply, in the nook's voice: what failed, then what to do about it.
enum ClaudeChatFailure: Equatable {
    case missingKey
    case rejectedKey
    case rateLimited
    case overloaded
    case offline(String)
    case declined
    case cutOff
    case keychain(String)
    case api(status: Int?, message: String)

    init?(_ error: any Error) {
        if error is KeychainError {
            self = .keychain(KeychainError.explanation(of: error))
            return
        }
        switch AnthropicMessagesClient.classify(error) {
        case .cancelled: return nil
        case .missingAPIKey: self = .missingKey
        case .network(let description): self = .offline(description)
        case .unreadableResponse: self = .api(status: nil, message: "The reply could not be read.")
        case .streamFailed(let kind, let message): self = Self.apiFailure(status: nil, kind: kind, message)
        case .api(let status, let kind, let message): self = Self.apiFailure(status: status, kind: kind, message)
        }
    }

    /// `stop_reason` values that end a reply without it being complete.
    init?(stopReason: String) {
        switch stopReason {
        case "refusal": self = .declined
        case "max_tokens": self = .cutOff
        default: return nil
        }
    }

    private static func apiFailure(status: Int?, kind: String?, _ message: String) -> ClaudeChatFailure {
        switch (status, kind) {
        case (401, _), (_, "authentication_error"): .rejectedKey
        case (429, _), (_, "rate_limit_error"): .rateLimited
        case (529, _), (_, "overloaded_error"): .overloaded
        default: .api(status: status, message: message)
        }
    }

    var message: String {
        switch self {
        case .missingKey: "No API key is saved. Add one in Settings."
        case .rejectedKey: "The API key was rejected. Check it in Settings."
        case .rateLimited: "Rate limit reached. Wait a moment, then send again."
        case .overloaded: "Claude is overloaded right now. Send again in a moment."
        case .offline(let description): "Couldn't reach the API. \(description)"
        case .declined: "Claude declined this request. Try asking it another way."
        case .cutOff: "The reply hit the length limit and stops here."
        case .keychain(let reason): "Couldn't read the keychain. \(reason)"
        case .api(let status?, let message): "The API returned error \(status): \(message)"
        case .api(nil, let message): "The API reported an error: \(message)"
        }
    }

    /// The failures the user fixes in the Settings window.
    var isFixedInSettings: Bool {
        self == .missingKey || self == .rejectedKey
    }
}
