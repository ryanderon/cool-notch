import SwiftUI

/// The card beside the headline: the tool in monospace, the state of the step, and a thin track.
struct ClaudeStepCard: View {
    @Environment(\.lofi) private var theme
    let status: ClaudeCodeStatus
    let stepStart: Date?

    var body: some View {
        let tint = status.stepTint(in: theme)
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Image(systemName: status.activeTool == nil ? status.phase.stepSystemImage : "wrench.adjustable.fill")
                    .font(.system(size: 10, weight: .bold))
                Text(status.activeTool ?? status.phase.label)
                    .font(status.activeTool == nil ? LofiFont.label(13, weight: .semibold) : LofiFont.code(13))
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .foregroundStyle(tint)
            if let subject = status.subject, status.phase.isOngoing {
                Text(subject)
                    .font(LofiFont.code(11, weight: .regular))
                    .foregroundStyle(theme.text)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(subject)
            }
            HStack(spacing: 5) {
                Text(status.stepCaption)
                    .font(LofiFont.label(12, weight: .regular))
                if let stepStart, status.phase.isOngoing {
                    // The system redraws this once a second, and only while the card is on screen and the
                    // step is still running.
                    Text(stepStart, style: .timer)
                        .font(LofiFont.counter(12, weight: .regular))
                }
            }
            .foregroundStyle(theme.muted)
            .lineLimit(1)
            ClaudeStepTrack(status: status, tint: tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .lofiCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(status.activeTool ?? status.phase.label), \(status.stepCaption)")
    }
}

/// The track under the step. How long a step will take is never known, so it is not a measure: a short
/// segment that slides to the far end once when a new step starts and rests there, a full bar when the
/// turn is finished, and an empty track for a session that has nothing to do.
private struct ClaudeStepTrack: View {
    private static let height: CGFloat = 3
    private static let segmentShare: CGFloat = 0.24

    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let status: ClaudeCodeStatus
    let tint: Color

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .trailing) {
                Capsule().fill(theme.line)
                if let share {
                    let width = proxy.size.width * share
                    Capsule()
                        .fill(tint)
                        .frame(width: width)
                        .id(step)
                        .transition(reduceMotion ? .opacity : .asymmetric(
                            insertion: .offset(x: width - proxy.size.width),
                            removal: .opacity
                        ))
                }
            }
            // The spring overshoots the far end; the clip keeps that inside the track.
            .clipShape(Capsule())
        }
        .frame(height: Self.height)
        .animation(reduceMotion ? .smooth(duration: 0.2) : .notchTab, value: step)
    }

    private var step: String { "\(status.sessionID) \(status.summary)" }

    private var share: CGFloat? {
        switch status.phase {
        case .idle: nil
        case .finished: 1
        case .working, .needsPermission, .waitingForInput: Self.segmentShare
        }
    }
}
