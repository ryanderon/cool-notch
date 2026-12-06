import SwiftUI

enum ClaudeTabMetric {
    static let headerHeight: CGFloat = 26
    static let headerGap: CGFloat = 8
}

/// The Claude tab of the open nook: a header that names the pane and switches it, and under it either the
/// Claude Code sessions or the chat.
struct ClaudeTabView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Nil until the tab appears; the pane then stays where the user put it for as long as the tab is open.
    @State private var chosenPane: ClaudePane?

    var body: some View {
        let pane = chosenPane ?? initialPane
        VStack(spacing: ClaudeTabMetric.headerGap) {
            ClaudeTabHeader(pane: pane) { chosenPane = $0 }
            ZStack {
                switch pane {
                case .progress:
                    ClaudeProgressView()
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
                case .chat:
                    // The chat holds a text field, which SwiftUI can move but not scale.
                    ClaudeChatView()
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 8)))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .animation(reduceMotion ? .smooth(duration: 0.2) : .notchTab, value: pane)
        .onAppear { chosenPane = chosenPane ?? initialPane }
    }

    private var initialPane: ClaudePane {
        let chat = model.claude.chat
        return ClaudePane.initial(
            hasSessions: !model.claude.sessions.isEmpty,
            hasConversation: !chat.transcript.isEmpty || chat.isReplying || !chat.draft.isEmpty
        )
    }
}

private struct ClaudeTabHeader: View {
    @Environment(AppModel.self) private var model
    @Environment(\.lofi) private var theme
    let pane: ClaudePane
    let show: (ClaudePane) -> Void

    var body: some View {
        HStack(spacing: LofiMetric.gap) {
            Label(pane.title, systemImage: pane.systemImage)
                .font(LofiFont.label(13))
                .foregroundStyle(theme.muted)
                .contentTransition(.opacity)
            Spacer(minLength: 0)
            if pane == .progress, !model.claude.sessions.isEmpty {
                // A session whose terminal was killed never reports its end, so the list can be cleared by hand.
                Button(action: model.forgetClaudeSessions) {
                    Image(systemName: "clear").foregroundStyle(theme.muted)
                }
                .buttonStyle(NotchGhostButtonStyle(size: ClaudeTabMetric.headerHeight))
                .help("Forget These Sessions")
                .accessibilityLabel("Forget These Sessions")
                .transition(.opacity.combined(with: .scale(scale: 0.7)))
            }
            ForEach(ClaudePane.allCases) { candidate in
                Button { show(candidate) } label: { Image(systemName: candidate.systemImage) }
                    .buttonStyle(ClaudePaneButtonStyle(isSelected: candidate == pane))
                    .help(candidate.title)
                    .accessibilityLabel(candidate.title)
                    .accessibilityAddTraits(candidate == pane ? .isSelected : [])
            }
        }
        .frame(height: ClaudeTabMetric.headerHeight)
    }
}

/// One of the two round pane switches: the shown pane's button carries the accent, the other stays quiet.
private struct ClaudePaneButtonStyle: ButtonStyle {
    @Environment(\.lofi) private var theme
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        ControlFace(isPressed: configuration.isPressed, tone: isSelected ? .accent : .plain) {
            configuration.label
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(isSelected ? theme.accent : theme.muted)
                .frame(width: ClaudeTabMetric.headerHeight, height: ClaudeTabMetric.headerHeight)
        }
    }
}
