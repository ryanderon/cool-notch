import SwiftUI

/// The pet's card in the open nook: who it is, what it is doing, its three needs, and the care actions.
/// A game or a chat takes over the card's body until it ends.
struct PetStatusCard: View {
    private enum Stage: Equatable {
        case care
        case game(PetGame)
        case chat
    }

    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let pet: PetStore
    let sprites: PetSpriteSheet
    @State private var stage = Stage.care

    /// The stages swap with a fade and a short rise. They hold the pet's Core Animation sprite, which
    /// SwiftUI can move and fade but not scale.
    var body: some View {
        VStack(spacing: LofiMetric.gap) {
            PetCardHeader(name: sprites.type.title, level: pet.state.level)
            ZStack {
                switch stage {
                case .care: careStage.transition(stageTransition)
                case .game(let game): gameStage(game).transition(stageTransition)
                case .chat: chatStage.transition(stageTransition)
                }
            }
            .frame(maxHeight: .infinity)
        }
        .animation(reduceMotion ? .smooth(duration: 0.2) : .notchTab, value: stage)
    }

    private var stageTransition: AnyTransition {
        reduceMotion ? .opacity : .asymmetric(insertion: .opacity.combined(with: .offset(y: 8)), removal: .opacity)
    }

    @ViewBuilder
    private var careStage: some View {
        if pet.state.hasRunAway(at: Date()) {
            WidgetMessage(
                systemImage: "pawprint",
                message: "Your \(sprites.type.title.lowercased()) wandered off. Food brings it back.",
                actionTitle: "Leave Food Out",
                action: pet.feed
            )
        } else {
            VStack(spacing: LofiMetric.gap) {
                PetCareSummary(pet: pet, sprites: sprites)
                    .frame(maxHeight: .infinity)
                PetActions(pet: pet, startGame: { stage = .game($0) }, startChat: { stage = .chat })
            }
        }
    }

    private func gameStage(_ game: PetGame) -> some View {
        HStack(spacing: LofiMetric.gap + 2) {
            PetSpriteView(
                frames: sprites.frames(for: .play, wearing: pet.state.accessory),
                isAnimating: model.isNotchVisibleToUser
            )
            .frame(width: 40, height: 40)
            PetGameView(game: game) { reward in
                stage = .care
                pet.play(reward: reward)
            }
            .holdsNookOpen(model.coordinator)
        }
    }

    private var chatStage: some View {
        HStack(spacing: LofiMetric.gap + 2) {
            PetAvatar(pet: pet, sprites: sprites, surroundings: model.petSurroundingsInNook, size: 44)
            PetChatView(pet: pet, species: sprites.type) { stage = .care }
                .holdsNookOpen(model.coordinator)
        }
    }
}

private struct PetCardHeader: View {
    @Environment(\.lofi) private var theme
    let name: String
    let level: Int

    var body: some View {
        HStack(spacing: LofiMetric.gap) {
            WidgetTitle(text: name)
            Text("Lv \(level)")
                .font(LofiFont.counter(12))
                .foregroundStyle(theme.muted)
                .contentTransition(.numericText(value: Double(level)))
                .animation(.notchTab, value: level)
                .accessibilityLabel("Level \(level)")
        }
        .frame(height: WidgetRhythm.titleRowHeight)
    }
}

/// The pet next to a line saying what it is doing and one bar per need.
private struct PetCareSummary: View {
    @Environment(AppModel.self) private var model
    @Environment(\.lofi) private var theme
    let pet: PetStore
    let sprites: PetSpriteSheet

    var body: some View {
        let surroundings = model.petSurroundingsInNook
        let stats = PetStats(state: pet.state, at: Date())
        let status = PetStatusLine.text(for: pet.currentAnimation(in: surroundings))
        HStack(spacing: LofiMetric.gap + 4) {
            PetAvatar(pet: pet, sprites: sprites, surroundings: surroundings, size: 56)
            VStack(alignment: .leading, spacing: LofiMetric.gap) {
                Text(status)
                    .font(LofiFont.label(13))
                    .foregroundStyle(theme.text)
                    .lineLimit(1)
                    .contentTransition(.opacity)
                    .animation(.smooth(duration: 0.2), value: status)
                ForEach(PetNeed.allCases) { need in
                    PetNeedBar(need: need, stats: stats)
                }
            }
        }
    }
}

/// A compact bar in the accent color. It turns to the signal color only when the need is urgent, so a
/// glance at the card says whether the pet needs anything.
private struct PetNeedBar: View {
    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let need: PetNeed
    let stats: PetStats

    /// The level only changes when the pet is cared for or the card is redrawn, so the bar springs to a new
    /// value once and rests.
    var body: some View {
        let level = need.level(in: stats)
        HStack(spacing: LofiMetric.gap) {
            Text(need.title)
                .font(LofiFont.label(12, weight: .regular))
                .foregroundStyle(theme.muted)
                .frame(width: 44, alignment: .leading)
            ProgressTrack(fraction: level / 100, fill: need.isCritical(in: stats) ? theme.signal : theme.accent)
                .animation(reduceMotion ? .smooth(duration: 0.2) : .notchTab, value: level)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(need.title)
        .accessibilityValue("\(Int(level)) percent")
    }
}

private struct PetGameView: View {
    let game: PetGame
    let finish: (_ reward: Double) -> Void

    var body: some View {
        switch game {
        case .catchBall: PetPlayGame(finish: finish)
        case .petSays: PetSaysGame(finish: finish)
        case .quickPaws: QuickPawsGame(finish: finish)
        }
    }
}
