import Foundation
import Observation
import OSLog

/// The Anthropic API key for the nook chat. It lives in the keychain and nowhere else; this type only
/// remembers whether one is saved, so views can explain what is missing without ever holding the key.
@Observable
final class ClaudeCredentials {
    enum State: Equatable {
        /// The keychain has not been asked yet; that happens when the Claude tab or its settings open.
        case unknown
        case missing
        case saved
        /// macOS refused the keychain operation; the text is the system's explanation.
        case unavailable(String)
    }

    private(set) var state: State = .unknown

    @ObservationIgnored private let store: KeychainSecretStore

    init(store: KeychainSecretStore = .anthropicAPIKey) {
        self.store = store
    }

    func refresh() async {
        adopt(await Self.state(in: store))
    }

    func save(_ apiKey: String) async {
        adopt(await Self.saving(apiKey, in: store))
    }

    func remove() async {
        adopt(await Self.removing(from: store))
    }

    /// Reads the key for one request; the caller hands it to the request and does not keep it.
    func apiKey() async throws -> String {
        try await Self.apiKey(in: store)
    }

    private func adopt(_ newState: State) {
        if case .unavailable(let reason) = newState {
            Logger.services.error("Keychain access for the API key failed: \(reason, privacy: .public)")
        }
        state = newState
    }

    // Keychain calls can wait on a system prompt, so every one of them runs off the main actor.

    @concurrent
    private nonisolated static func state(in store: KeychainSecretStore) async -> State {
        do {
            return try store.read() == nil ? .missing : .saved
        } catch {
            return .unavailable(KeychainError.explanation(of: error))
        }
    }

    @concurrent
    private nonisolated static func saving(_ apiKey: String, in store: KeychainSecretStore) async -> State {
        do {
            try store.save(apiKey)
            return .saved
        } catch {
            return .unavailable(KeychainError.explanation(of: error))
        }
    }

    @concurrent
    private nonisolated static func removing(from store: KeychainSecretStore) async -> State {
        do {
            try store.remove()
            return .missing
        } catch {
            return .unavailable(KeychainError.explanation(of: error))
        }
    }

    @concurrent
    private nonisolated static func apiKey(in store: KeychainSecretStore) async throws -> String {
        guard let apiKey = try store.read(), !apiKey.isEmpty else { throw AnthropicError.missingAPIKey }
        return apiKey
    }
}
