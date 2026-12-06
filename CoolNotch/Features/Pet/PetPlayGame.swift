import SwiftUI

/// A tiny click game: catch the ball as many times as possible before time runs out.
/// The game's only timer is the countdown task, which ends with the game.
struct PetPlayGame: View {
    static let duration: Duration = .seconds(6)
    static let rewardPerCatch = 6.0

    @Environment(\.lofi) private var theme
    let finish: (_ reward: Double) -> Void
    @State private var catches = 0
    @State private var ballPosition = CGPoint(x: 0.5, y: 0.5)

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                PetGameBoard()
                Text("\(catches)")
                    .font(LofiFont.counter(28, weight: .semibold))
                    .foregroundStyle(theme.line)
                    .contentTransition(.numericText(value: Double(catches)))
                    .animation(.notchPress, value: catches)
                    .accessibilityLabel("\(catches) catches")
                Button(action: catchBall) {
                    Circle().fill(theme.accent).frame(width: 18, height: 18)
                }
                .buttonStyle(PetBoardPressStyle())
                .accessibilityLabel("Ball")
                .position(x: ballPosition.x * proxy.size.width, y: ballPosition.y * proxy.size.height)
                // The ball hops to its next spot and settles; nothing moves between catches.
                .animation(.notchHover, value: ballPosition)
            }
        }
        .task {
            do {
                try await Task.sleep(for: Self.duration)
            } catch {
                return // The nook closed mid-game; no reward.
            }
            finish(Double(catches) * Self.rewardPerCatch + 5)
        }
    }

    private func catchBall() {
        catches += 1
        ballPosition = CGPoint(x: .random(in: 0.12...0.88), y: .random(in: 0.15...0.85))
    }
}

/// The surface the games are played on: one tone above the card, like a text field.
struct PetGameBoard: View {
    var body: some View {
        Color.clear.widgetInset()
    }
}

/// Press feedback for things on a game board (the ball, a pad, the paw): a squash that springs back.
struct PetBoardPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.92 : 1)
            .animation(.notchPress, value: configuration.isPressed)
    }
}
