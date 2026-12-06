import SwiftUI

/// Repeat the pet's sequence of pads. A pad is known by its place, not its color, so the lit one simply
/// takes the accent. The only timers are the playback tasks, which end with the view.
struct PetSaysGame: View {
    private static let lit: Duration = .milliseconds(420)
    private static let gap: Duration = .milliseconds(160)

    @Environment(\.lofi) private var theme
    let finish: (_ reward: Double) -> Void
    @State private var round = PetSaysRound(firstPad: Int.random(in: 0..<PetSaysRound.padCount))
    @State private var litPad: Int?
    @State private var isShowingSequence = true
    @State private var playbackID = 0

    var body: some View {
        VStack(spacing: 4) {
            WidgetCaption(text: isShowingSequence ? "Watch" : "Your turn, round \(round.clearedRounds + 1)")
            Grid(horizontalSpacing: 4, verticalSpacing: 4) {
                GridRow { pad(0); pad(1) }
                GridRow { pad(2); pad(3) }
            }
        }
        .task(id: playbackID) { await playSequence() }
    }

    private func pad(_ index: Int) -> some View {
        PetSaysPad(isLit: litPad == index) { press(index) }
            .disabled(isShowingSequence)
            .accessibilityLabel("Pad \(index + 1)")
    }

    private func playSequence() async {
        isShowingSequence = true
        do {
            try await Task.sleep(for: .milliseconds(400))
            for pad in round.sequence {
                litPad = pad
                try await Task.sleep(for: Self.lit)
                litPad = nil
                try await Task.sleep(for: Self.gap)
            }
        } catch {
            return // The nook closed mid-game; no reward.
        }
        isShowingSequence = false
    }

    private func press(_ index: Int) {
        switch round.press(index) {
        case .correct: break
        case .roundComplete:
            round.extend(with: Int.random(in: 0..<PetSaysRound.padCount))
            playbackID += 1
        case .mistake, .won:
            finish(round.reward)
        }
    }
}

/// One of the four pads. It swells as it lights up, brightens under the pointer, and squashes when pressed;
/// each of those is a single spring that ends by itself.
private struct PetSaysPad: View {
    @Environment(\.lofi) private var theme
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false
    let isLit: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            RoundedRectangle(cornerRadius: LofiMetric.controlRadius, style: .continuous)
                .fill(fill)
                .scaleEffect(isLit && !reduceMotion ? 1.05 : 1)
        }
        .buttonStyle(PetBoardPressStyle())
        .onHover { isHovered = $0 && isEnabled }
        .animation(.notchPress, value: isLit)
        .animation(.notchHover, value: isHovered)
    }

    private var fill: Color {
        if isLit { return theme.accent }
        return isHovered ? theme.hover : theme.raised
    }
}

/// Tap the paw as soon as it pops up, three times. Each attempt's wait is a task that ends with the view.
struct QuickPawsGame: View {
    @Environment(\.lofi) private var theme
    let finish: (_ reward: Double) -> Void
    @State private var reactions: [TimeInterval?] = []
    @State private var shownAt: Date?

    var body: some View {
        Button(action: tap) {
            ZStack {
                PetGameBoard()
                if shownAt != nil {
                    Image(systemName: "pawprint.fill")
                        .font(.system(size: 26))
                        .foregroundStyle(theme.accent)
                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                } else if let last = reactions.last {
                    Text(Self.result(of: last))
                        .font(LofiFont.counter(13))
                        .foregroundStyle(theme.muted)
                        .transition(.opacity)
                } else {
                    WidgetCaption(text: "Wait for the paw")
                }
            }
        }
        .buttonStyle(PetBoardPressStyle())
        .accessibilityLabel(shownAt == nil ? "Wait for the paw" : "Paw")
        .task(id: reactions.count) { await waitForNextPaw() }
    }

    private static func result(of reaction: TimeInterval?) -> String {
        guard let reaction else { return "Too soon" }
        return "\(Int(reaction * 1000)) ms"
    }

    private func waitForNextPaw() async {
        guard reactions.count < QuickPawsScoring.attempts else {
            finish(QuickPawsScoring.reward(forReactions: reactions))
            return
        }
        do {
            try await Task.sleep(for: .seconds(Double.random(in: QuickPawsScoring.waitRange)))
            // The fastest shared spring: the paw has to be on screen at once for the reaction to count.
            withAnimation(.notchPress) { shownAt = Date() }
            // A paw left untouched counts as a miss rather than waiting forever.
            try await Task.sleep(for: .seconds(QuickPawsScoring.slowestReaction * 2))
            record(nil)
        } catch {
            return // Tapped (the task restarts) or the nook closed.
        }
    }

    private func tap() {
        record(shownAt.map { Date().timeIntervalSince($0) })
    }

    private func record(_ reaction: TimeInterval?) {
        withAnimation(.notchPress) {
            shownAt = nil
            reactions.append(reaction)
        }
    }
}
