import Foundation
import Observation

@Observable
final class ClaudeSettings {
    private enum Keys {
        static let isCodeIntegrationEnabled = SettingKey(name: "claude.codeIntegrationEnabled", defaultValue: true)
        static let chatModel = SettingKey(name: "claude.chatModel", defaultValue: ClaudeChatModel.opus)
        static let answersPermissions = SettingKey(name: "claude.answersPermissions", defaultValue: true)
        static let answerWindowSeconds = SettingKey(name: "claude.answerWindowSeconds", defaultValue: 60)
    }

    /// The waits offered for "Answer within", in seconds.
    static let answerWindowChoices = [15, 30, 60, 120, 300]

    @ObservationIgnored private let defaults: UserDefaults

    /// While on, CoolNotch listens on its hook socket and shows Claude Code sessions. Off closes the socket.
    var isCodeIntegrationEnabled: Bool {
        didSet { defaults.set(isCodeIntegrationEnabled, for: Keys.isCodeIntegrationEnabled) }
    }
    var chatModel: ClaudeChatModel {
        didSet { defaults.set(chatModel, for: Keys.chatModel) }
    }
    /// While on, a permission request shows Allow and Deny in the notch.
    var answersPermissions: Bool {
        didSet { defaults.set(answersPermissions, for: Keys.answersPermissions) }
    }
    /// How long a request waits for an answer in the notch before it is handed back to the terminal.
    var answerWindowSeconds: Int {
        didSet { defaults.set(answerWindowSeconds, for: Keys.answerWindowSeconds) }
    }

    /// Nil while permission requests are left to the terminal.
    var answerWindow: Duration? {
        answersPermissions ? .seconds(answerWindowSeconds) : nil
    }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        isCodeIntegrationEnabled = defaults.value(for: Keys.isCodeIntegrationEnabled)
        chatModel = defaults.value(for: Keys.chatModel)
        answersPermissions = defaults.value(for: Keys.answersPermissions)
        answerWindowSeconds = defaults.value(for: Keys.answerWindowSeconds)
    }

    func resetToDefaults() {
        isCodeIntegrationEnabled = Keys.isCodeIntegrationEnabled.defaultValue
        chatModel = Keys.chatModel.defaultValue
        answersPermissions = Keys.answersPermissions.defaultValue
        answerWindowSeconds = Keys.answerWindowSeconds.defaultValue
    }
}
