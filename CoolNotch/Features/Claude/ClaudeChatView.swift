import SwiftUI

/// The chat pane of the Claude tab. Which of its states shows depends on whether an API key is saved.
struct ClaudeChatView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let credentials = model.claude.credentials
        Group {
            switch credentials.state {
            case .unknown:
                WidgetMessage(systemImage: "key", message: "Checking the keychain for your API key...")
            case .missing:
                WidgetMessage(
                    systemImage: "key",
                    message: "Chat needs an Anthropic API key. It is kept in your keychain.",
                    actionTitle: "Add a Key in Settings",
                    action: { model.openSettings(showing: .claude) }
                )
            case .unavailable(let reason):
                WidgetMessage(
                    systemImage: "exclamationmark.triangle",
                    message: "The keychain could not be read. \(reason)",
                    actionTitle: "Open Settings",
                    action: { model.openSettings(showing: .claude) }
                )
            case .saved:
                ClaudeConversationView(chat: model.claude.chat)
            }
        }
        // Asked each time the pane opens, so a key saved or removed in Settings shows up here.
        .task { await credentials.refresh() }
    }
}

private struct ClaudeConversationView: View {
    @Environment(AppModel.self) private var model
    @Bindable var chat: ClaudeChat
    @FocusState private var isAsking: Bool

    var body: some View {
        VStack(spacing: LofiMetric.gap) {
            ClaudeTranscriptView(chat: chat)
            HStack(spacing: LofiMetric.gap) {
                Button(action: chat.startNewConversation) { Image(systemName: "square.and.pencil") }
                    .buttonStyle(NotchIconButtonStyle(size: ClaudeChatMetric.inputHeight))
                    .disabled(chat.transcript.isEmpty && chat.failure == nil)
                    .help("New Chat")
                    .accessibilityLabel("New Chat")
                ClaudeQuestionField(text: $chat.draft, submit: send)
                    .focused($isAsking)
                ClaudeSendButton(chat: chat, send: send)
            }
        }
        .modifier(NookHold(coordinator: model.coordinator, isTyping: isAsking, isReplying: chat.isReplying))
    }

    private func send() {
        chat.send(using: model.settings.claude.chatModel)
    }
}

private enum ClaudeChatMetric {
    static let inputHeight: CGFloat = 28
}

private struct ClaudeQuestionField: View {
    @Environment(\.lofi) private var theme
    @Binding var text: String
    let submit: () -> Void

    var body: some View {
        TextField("Ask Claude...", text: $text)
            .textFieldStyle(.plain)
            .font(LofiFont.label(13, weight: .regular))
            .foregroundStyle(theme.text)
            .padding(.horizontal, 12)
            .frame(height: ClaudeChatMetric.inputHeight)
            .background(theme.raised, in: Capsule())
            .onSubmit(submit)
    }
}

/// Send while idle, stop while a reply is arriving. Send is the one accent in the pane. The two swap with
/// a small spring so the change of meaning is seen.
private struct ClaudeSendButton: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let chat: ClaudeChat
    let send: () -> Void

    var body: some View {
        ZStack {
            if chat.isReplying {
                Button(action: chat.stop) { Image(systemName: "stop.fill") }
                    .buttonStyle(NotchIconButtonStyle(size: ClaudeChatMetric.inputHeight))
                    .help("Stop")
                    .accessibilityLabel("Stop")
                    .transition(swap)
            } else {
                Button(action: send) { Image(systemName: "arrow.up") }
                    .buttonStyle(AccentIconButtonStyle(size: ClaudeChatMetric.inputHeight))
                    .disabled(chat.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .help("Send")
                    .accessibilityLabel("Send")
                    .transition(swap)
            }
        }
        .animation(reduceMotion ? .smooth(duration: 0.2) : .notchTab, value: chat.isReplying)
    }

    private var swap: AnyTransition {
        reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.6))
    }
}

/// `NotchIconButtonStyle` in the accent tone, for a view's single primary action.
private struct AccentIconButtonStyle: ButtonStyle {
    let size: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        ControlFace(isPressed: configuration.isPressed, tone: .accent) {
            configuration.label
                .font(.system(size: size * 0.5, weight: .bold))
                .frame(width: size, height: size)
        }
    }
}

/// Keeps the nook open while a question is being typed or a reply is arriving, and lets go when the view
/// goes away, so every "began" the coordinator hears is followed by its "ended".
private struct NookHold: ViewModifier {
    let coordinator: ActivityCoordinator
    let isTyping: Bool
    let isReplying: Bool
    @State private var hasReportedTyping = false
    @State private var hasReportedReply = false

    func body(content: Content) -> some View {
        content
            .onChange(of: isTyping, initial: true) { _, typing in
                if typing { beginTyping() } else { endTyping() }
            }
            .onChange(of: isReplying, initial: true) { _, replying in
                if replying { beginReply() } else { endReply() }
            }
            .onDisappear {
                endTyping()
                endReply()
            }
    }

    private func beginTyping() {
        guard !hasReportedTyping else { return }
        hasReportedTyping = true
        coordinator.typingBegan()
    }

    private func endTyping() {
        guard hasReportedTyping else { return }
        hasReportedTyping = false
        coordinator.typingEnded()
    }

    private func beginReply() {
        guard !hasReportedReply else { return }
        hasReportedReply = true
        coordinator.interactionBegan()
    }

    private func endReply() {
        guard hasReportedReply else { return }
        hasReportedReply = false
        coordinator.interactionEnded()
    }
}
