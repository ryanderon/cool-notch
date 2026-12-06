import SwiftUI

enum ClaudeProgressMetric {
    static let cardWidth: CGFloat = 178
    /// A permission card shows a command and two buttons, so it takes more of the pane.
    static let permissionCardWidth: CGFloat = 214
    /// Drops the card to the level of the step line, so the headline keeps the full width above it.
    static let cardTopInset: CGFloat = 14
    static let glyphWidth: CGFloat = 18
    static let rowGap: CGFloat = 8
    static let headlineCharacterSide: CGFloat = 40
}

/// The Progress pane: the session that most needs the user as a character with its current step, a card
/// for the tool it is running (or the permission it asks for), and everyone else as a row of characters.
struct ClaudeProgressView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let roster = ClaudeProgressRoster(sessions: model.claude.sessions, helpers: model.claude.helpers)
        ZStack(alignment: .topLeading) {
            if let headline = roster.headline {
                sessions(headline: headline, crew: roster.crew)
                    .transition(.opacity)
            } else {
                ClaudeProgressPlaceholder()
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .animation(reduceMotion ? .smooth(duration: 0.2) : .notchTab, value: roster)
        // One small file read per opening of the pane, to tell "nothing running" from "hooks missing".
        .task { model.claude.hooks.refresh() }
    }

    private func sessions(headline: ClaudeCodeStatus, crew: [ClaudeCrewMember]) -> some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: ClaudeProgressMetric.rowGap) {
                ClaudeHeadline(status: headline)
                ClaudeCrewRow(crew: crew)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if headline.isAnswerable {
                ClaudePermissionCard(status: headline)
                    .frame(width: ClaudeProgressMetric.permissionCardWidth)
                    .transition(.opacity.combined(with: .scale(scale: 0.94)))
            } else {
                ClaudeStepCard(status: headline, stepStart: model.claude.stepStart(of: headline.sessionID))
                    .frame(width: ClaudeProgressMetric.cardWidth)
                    .padding(.top, ClaudeProgressMetric.cardTopInset)
                    .transition(.opacity)
            }
        }
    }
}

extension ClaudeCodeStatus {
    /// Signal only where the user has to act; everything else about a session carries the accent.
    func stepTint(in theme: LofiTheme) -> Color {
        phase == .needsPermission ? theme.signal : theme.accent
    }
}

/// The session's character, "Claude · project" beside it and, under that, what the session is doing.
private struct ClaudeHeadline: View {
    let status: ClaudeCodeStatus

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            ClaudeCharacterView(
                seed: status.sessionID,
                pose: ClaudeCharacterPose(status: status),
                size: ClaudeProgressMetric.headlineCharacterSide
            )
            ClaudeHeadlineText(status: status)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Claude, \(status.projectName), \(status.summary)")
    }
}

private struct ClaudeHeadlineText: View {
    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let status: ClaudeCodeStatus

    var body: some View {
        let tint = status.stepTint(in: theme)
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Claude")
                    .font(LofiFont.label(17, weight: .semibold))
                    .foregroundStyle(theme.text)
                    .fixedSize()
                Circle()
                    .fill(tint)
                    .frame(width: 5, height: 5)
                    // A shape's baseline is its bottom edge; this lifts the dot to the middle of the text.
                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] + 4 }
                Text(status.projectName)
                    .font(LofiFont.label(13, weight: .semibold))
                    .foregroundStyle(tint)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            HStack(spacing: 8) {
                Image(systemName: status.phase.stepSystemImage)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(tint)
                    .frame(width: ClaudeProgressMetric.glyphWidth)
                Text(status.summary)
                    .font(LofiFont.label(13, weight: .regular))
                    .foregroundStyle(theme.text)
                    .lineLimit(1)
            }
            .id(status.summary)
            .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 6)))
        }
    }
}

/// Why no session is shown, and the one button that changes it.
private struct ClaudeProgressPlaceholder: View {
    @Environment(AppModel.self) private var model
    @Environment(\.lofi) private var theme

    var body: some View {
        let vacancy = ClaudeProgressVacancy(
            isIntegrationEnabled: model.settings.claude.isCodeIntegrationEnabled,
            hooks: model.claude.hooks.state
        )
        VStack(alignment: .leading, spacing: ClaudeProgressMetric.rowGap) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: "terminal.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(theme.muted)
                    .frame(width: ClaudeProgressMetric.glyphWidth)
                Text("Claude")
                    .font(LofiFont.label(17, weight: .semibold))
                    .foregroundStyle(theme.text)
                Text(vacancy.title)
                    .font(LofiFont.label(13))
                    .foregroundStyle(theme.muted)
            }
            Text(vacancy.message)
                .font(LofiFont.label(13, weight: .regular))
                .foregroundStyle(theme.muted)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            if let actionTitle = vacancy.actionTitle {
                Button(actionTitle) { model.openSettings(showing: .claude) }
                    .buttonStyle(NotchButtonStyle(isProminent: true))
            }
        }
    }
}
