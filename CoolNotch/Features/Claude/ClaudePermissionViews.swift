import SwiftUI

/// Deny and Allow for a session's open permission request. The answer travels back through the waiting
/// hook, so Claude Code carries on without anyone touching the terminal.
struct ClaudePermissionButtons: View {
    @Environment(AppModel.self) private var model
    let status: ClaudeCodeStatus

    var body: some View {
        HStack(spacing: LofiMetric.gap) {
            Button("Deny") { model.answerClaudePermission(for: status.sessionID, with: .deny) }
                .buttonStyle(NotchButtonStyle())
            Button("Allow") { model.answerClaudePermission(for: status.sessionID, with: .allow) }
                .buttonStyle(NotchButtonStyle(isProminent: true))
        }
        .fixedSize()
    }
}

extension ClaudeCodeStatus {
    /// What the request is about when the tool's input had nothing to show.
    var permissionSubject: String {
        subject ?? "No details were sent with this request."
    }
}

/// The card beside the headline while its session asks for a permission: the tool, what it would act on,
/// and the two answers.
struct ClaudePermissionCard: View {
    @Environment(\.lofi) private var theme
    let status: ClaudeCodeStatus

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(status.summary, systemImage: "hand.raised.fill")
                .font(LofiFont.label(13, weight: .semibold))
                .foregroundStyle(theme.signal)
                .lineLimit(1)
            Text(status.permissionSubject)
                .font(LofiFont.code(11, weight: .regular))
                .foregroundStyle(status.subject == nil ? theme.muted : theme.text)
                .lineLimit(2)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, minHeight: 28, alignment: .topLeading)
                // The whole command, for when two lines are not enough to judge it.
                .help(status.permissionSubject)
            ClaudePermissionButtons(status: status)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .lofiCard()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(status.summary) \(status.permissionSubject)")
    }
}

/// The row that drops under the Claude Code live activity while a permission can be answered: what is
/// asked, in one line, and the two answers.
struct ClaudePermissionBanner: View {
    @Environment(\.lofi) private var theme
    let status: ClaudeCodeStatus

    var body: some View {
        HStack(spacing: 10) {
            Text(status.permissionSubject)
                .font(LofiFont.code(11, weight: .regular))
                .foregroundStyle(status.subject == nil ? theme.muted : theme.text)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
                .help(status.permissionSubject)
            ClaudePermissionButtons(status: status)
        }
        .padding(.horizontal, NotchLayout.permissionBannerMargin)
    }
}
