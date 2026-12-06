import Foundation
import Security

nonisolated enum KeychainError: Error, Equatable {
    case unexpectedStatus(OSStatus)
    /// The stored item is not UTF-8 text, so it was not written by this app.
    case unreadableSecret

    /// The system's own wording for a failed keychain call, for example "User interaction is not allowed."
    static func explanation(of error: any Error) -> String {
        guard case .unexpectedStatus(let status) = error as? KeychainError else {
            return "The saved item is not a text key."
        }
        return SecCopyErrorMessageString(status, nil) as String? ?? "Keychain error \(status)."
    }
}

/// One secret in the user's login keychain, stored as a generic password. The secret never touches
/// UserDefaults or a log. Calls can block while macOS asks the user to allow access, so run them off the
/// main thread.
nonisolated struct KeychainSecretStore: Sendable {
    static let anthropicAPIKey = KeychainSecretStore(
        service: AppIdentity.bundleIdentifier,
        account: "anthropic-api-key"
    )

    let service: String
    let account: String

    private var itemQuery: [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account
        ]
    }

    /// Returns nil when nothing is stored.
    func read() throws -> String? {
        var query = itemQuery
        query[kSecReturnData] = true
        query[kSecMatchLimit] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw KeychainError.unexpectedStatus(status) }
        guard let data = item as? Data, let secret = String(data: data, encoding: .utf8) else {
            throw KeychainError.unreadableSecret
        }
        return secret
    }

    func save(_ secret: String) throws {
        let value: [CFString: Any] = [kSecValueData: Data(secret.utf8)]
        var status = SecItemUpdate(itemQuery as CFDictionary, value as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(itemQuery.merging(value) { _, new in new } as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw KeychainError.unexpectedStatus(status) }
    }

    func remove() throws {
        let status = SecItemDelete(itemQuery as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.unexpectedStatus(status)
        }
    }
}
