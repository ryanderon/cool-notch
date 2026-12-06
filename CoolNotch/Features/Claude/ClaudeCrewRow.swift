import SwiftUI

private enum ClaudeCrewMetric {
    static let sessionSide: CGFloat = 26
    /// Subagents are drawn smaller than sessions: they work for one.
    static let helperSide: CGFloat = 20
    static let memberWidth: CGFloat = 52
}

/// Everyone who is not the headline, as characters under a hairline: the headline's subagents, then the
/// other sessions. The row scrolls sideways when more are running than fit.
struct ClaudeCrewRow: View {
    @Environment(\.lofi) private var theme
    let crew: [ClaudeCrewMember]

    var body: some View {
        if !crew.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Rectangle()
                    .fill(theme.line)
                    .frame(height: 1)
                ScrollView(.horizontal) {
                    HStack(alignment: .bottom, spacing: 4) {
                        ForEach(crew) { member in
                            ClaudeCrewMemberView(member: member)
                                .transition(.opacity.combined(with: .scale(scale: 0.6, anchor: .bottom)))
                        }
                    }
                }
                .scrollIndicators(.never)
            }
            .transition(.opacity)
        }
    }
}

private struct ClaudeCrewMemberView: View {
    @Environment(\.lofi) private var theme
    let member: ClaudeCrewMember

    var body: some View {
        VStack(spacing: 1) {
            ClaudeCharacterView(
                seed: member.id,
                pose: member.pose,
                size: member.isHelper ? ClaudeCrewMetric.helperSide : ClaudeCrewMetric.sessionSide
            )
            Text(member.title)
                .font(LofiFont.label(10, weight: member.isHelper ? .regular : .medium))
                .foregroundStyle(member.pose == .asking ? theme.signal : (member.isHelper ? theme.muted : theme.text))
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .frame(width: ClaudeCrewMetric.memberWidth)
        .help("\(member.title): \(member.summary)")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(member.title), \(member.summary)")
    }
}
