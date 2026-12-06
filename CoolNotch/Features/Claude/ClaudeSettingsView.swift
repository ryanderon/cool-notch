import SwiftUI

struct ClaudeSettingsView: View {
    @Environment(AppModel.self) private var model
    @Bindable var claude: ClaudeSettings

    var body: some View {
        Form {
            ClaudeCodeSettingsSection(claude: claude, hub: model.claude)
            ClaudeChatSettingsSection(claude: claude, credentials: model.claude.credentials)
        }
        .formStyle(.grouped)
        // Both are read when the pane opens, never at launch: one small file and one keychain lookup.
        .task {
            model.claude.hooks.refresh()
            await model.claude.credentials.refresh()
        }
    }
}

private struct ClaudeCodeSettingsSection: View {
    @Bindable var claude: ClaudeSettings
    let hub: ClaudeHub

    var body: some View {
        let hooks = hub.hooks
        Section("Claude Code") {
            Toggle("Show Claude Code sessions in the notch", isOn: $claude.isCodeIntegrationEnabled)
            LabeledContent("Hooks") {
                HStack(spacing: 8) {
                    Text(hooks.state.title)
                        .foregroundStyle(.secondary)
                    Button("Install Hooks", action: hooks.install)
                        .disabled(hooks.state == .installed || hooks.state == .unreadable)
                    Button("Remove Hooks", action: hooks.remove)
                        .disabled(hooks.state != .installed && hooks.state != .outdated)
                }
            }
            if let problem = hooks.lastFailure ?? hub.listenerFailure ?? hooks.state.problem {
                Label(problem, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            Toggle("Answer permission requests from the notch", isOn: $claude.answersPermissions)
            Picker("Answer within", selection: $claude.answerWindowSeconds) {
                ForEach(ClaudeSettings.answerWindowChoices, id: \.self) { seconds in
                    Text(Duration.seconds(seconds).formatted(.units(allowed: [.minutes, .seconds], width: .wide)))
                        .tag(seconds)
                }
            }
            .disabled(!claude.answersPermissions)
            Text("""
                When Claude Code asks to run a tool, the notch shows what it wants and Allow and Deny. After the \
                time above with no answer, the request goes back to the terminal, where it can always be \
                answered as well. Needs the current hooks: update them here after updating CoolNotch.
                """)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("""
                Installing adds one command per hook event to ~/.claude/settings.json. Your other settings and \
                hooks are kept, and a dated backup of the file is saved next to it first. The command hands each \
                event to CoolNotch over a local socket and does nothing while CoolNotch is not running.
                """)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

private extension ClaudeHookInstaller.State {
    var title: String {
        switch self {
        case .unknown: "Checking…"
        case .installed: "Installed"
        case .outdated: "Needs an update"
        case .notInstalled: "Not installed"
        case .unreadable: "Settings file unreadable"
        }
    }

    var problem: String? {
        switch self {
        case .outdated:
            "The hooks were installed by another version of CoolNotch. Install them again to update."
        case .unreadable:
            "~/.claude/settings.json is not valid JSON, so CoolNotch will not edit it. Fix it, then reopen this pane."
        case .unknown, .installed, .notInstalled:
            nil
        }
    }
}

private struct ClaudeChatSettingsSection: View {
    @Bindable var claude: ClaudeSettings
    let credentials: ClaudeCredentials
    @State private var enteredKey = ""

    var body: some View {
        Section("Chat") {
            LabeledContent("API key", value: credentials.state.title)
            HStack(spacing: 8) {
                SecureField("Anthropic API key", text: $enteredKey)
                    .textFieldStyle(.roundedBorder)
                    .labelsHidden()
                    .onSubmit(saveKey)
                Button("Save", action: saveKey)
                    .disabled(trimmedKey.isEmpty)
                Button("Remove", role: .destructive, action: removeKey)
                    .disabled(credentials.state != .saved)
            }
            Picker("Model", selection: $claude.chatModel) {
                ForEach(ClaudeChatModel.allCases) { Text($0.title).tag($0) }
            }
            Text("""
                \(claude.chatModel.summary) The key is stored in your login keychain, never in a file, and is sent \
                only to api.anthropic.com when you send a message. Conversations are kept in memory until you \
                start a new chat or quit CoolNotch.
                """)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var trimmedKey: String {
        enteredKey.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func saveKey() {
        let apiKey = trimmedKey
        guard !apiKey.isEmpty else { return }
        enteredKey = ""
        Task { await credentials.save(apiKey) }
    }

    private func removeKey() {
        Task { await credentials.remove() }
    }
}

private extension ClaudeCredentials.State {
    var title: String {
        switch self {
        case .unknown: "Checking…"
        case .missing: "Not set"
        case .saved: "Saved in your keychain"
        case .unavailable(let reason): "Keychain unavailable: \(reason)"
        }
    }
}
