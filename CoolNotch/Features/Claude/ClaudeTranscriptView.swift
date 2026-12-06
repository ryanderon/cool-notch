import SwiftUI

/// The scrolling conversation. It stays pinned to the newest line while a reply grows.
struct ClaudeTranscriptView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let chat: ClaudeChat

    var body: some View {
        if chat.transcript.isEmpty && chat.failure == nil && !chat.isReplying {
            WidgetMessage(systemImage: "text.bubble", message: "Nothing asked yet. This chat lives in memory only.")
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: LofiMetric.gap) {
                    ForEach(chat.transcript.turns) { turn in
                        ClaudeTurnView(turn: turn)
                            .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 10)))
                    }
                    ClaudeReplyStatus(activity: chat.activity)
                    if let failure = chat.failure {
                        ClaudeFailureNote(failure: failure)
                            .transition(.opacity)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                // A new turn rises into place; text streaming into the last turn does not animate.
                .animation(reduceMotion ? .smooth(duration: 0.2) : .notchTab, value: chat.transcript.turns.count)
                .animation(.smooth(duration: 0.2), value: chat.failure)
            }
            .defaultScrollAnchor(.bottom)
            .scrollIndicators(.never)
        }
    }
}

private struct ClaudeTurnView: View {
    @Environment(\.lofi) private var theme
    let turn: ClaudeTranscript.Turn

    private var bubble: RoundedRectangle {
        RoundedRectangle(cornerRadius: LofiMetric.controlRadius, style: .continuous)
    }

    var body: some View {
        switch turn.speaker {
        case .user:
            Text(turn.text)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(theme.raised, in: bubble)
                .padding(.leading, 36)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .modifier(TranscriptText())
        case .claude:
            Text(turn.text)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .modifier(TranscriptText())
        }
    }
}

private struct TranscriptText: ViewModifier {
    @Environment(\.lofi) private var theme

    func body(content: Content) -> some View {
        content
            .font(LofiFont.label(13, weight: .regular))
            .foregroundStyle(theme.text)
    }
}

/// What is happening before the first word arrives. Plain text on purpose: no spinner, nothing loops.
private struct ClaudeReplyStatus: View {
    @Environment(\.lofi) private var theme
    let activity: ClaudeChat.Activity

    var body: some View {
        if let label {
            Text(label)
                .font(LofiFont.label(12, weight: .regular))
                .foregroundStyle(theme.muted)
        }
    }

    private var label: String? {
        switch activity {
        case .sending: "Sending..."
        case .thinking: "Thinking..."
        case .idle, .writing: nil
        }
    }
}

private struct ClaudeFailureNote: View {
    @Environment(AppModel.self) private var model
    @Environment(\.lofi) private var theme
    let failure: ClaudeChatFailure

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(theme.signal)
                Text(failure.message)
                    .font(LofiFont.label(12, weight: .regular))
                    .foregroundStyle(theme.text)
                    .lineLimit(4)
            }
            if failure.isFixedInSettings {
                Button("Open Settings", action: { model.openSettings(showing: .claude) })
                    .buttonStyle(NotchButtonStyle())
            }
        }
    }
}
