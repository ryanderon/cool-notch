import SwiftUI

extension ClaudeCodeStatus.Phase {
    var systemImage: String {
        switch self {
        case .idle: "terminal"
        case .working: "terminal.fill"
        case .needsPermission: "hand.raised.fill"
        case .waitingForInput: "text.cursor"
        case .finished: "checkmark.circle.fill"
        }
    }

    /// The glyph in front of a step line in the Progress pane: a play mark while something runs.
    var stepSystemImage: String {
        switch self {
        case .idle: "pause.fill"
        case .working: "play.fill"
        case .needsPermission: "hand.raised.fill"
        case .waitingForInput: "text.cursor"
        case .finished: "checkmark"
        }
    }

    /// Signal only where the user has to act; accent where something is ready for them.
    func tint(in theme: LofiTheme) -> Color {
        switch self {
        case .needsPermission: theme.signal
        case .waitingForInput, .finished: theme.accent
        case .idle, .working: theme.text
        }
    }
}

/// Leading wing of the Claude Code live activity: the session's character acting out what it is doing,
/// and one word for it.
struct ClaudeActivityIcon: View {
    @Environment(\.lofi) private var theme
    let status: ClaudeCodeStatus
    /// The side of the square the activity's left content fits in.
    let side: CGFloat

    var body: some View {
        HStack(spacing: 5) {
            ClaudeCharacterView(seed: status.sessionID, pose: ClaudeCharacterPose(status: status), size: side)
            Text(status.wingLabel)
                .font(LofiFont.label(11))
                .foregroundStyle(status.phase == .needsPermission ? theme.signal : theme.muted)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Claude Code, \(status.summary)")
    }
}

/// Trailing wing: the project the session belongs to.
struct ClaudeActivityDetail: View {
    @Environment(\.lofi) private var theme
    let status: ClaudeCodeStatus

    var body: some View {
        Text(status.projectName)
            .font(LofiFont.label(11))
            .foregroundStyle(theme.text)
            .lineLimit(1)
            .truncationMode(.middle)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, alignment: .trailing)
    }
}
