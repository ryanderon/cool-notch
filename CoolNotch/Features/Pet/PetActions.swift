import SwiftUI

/// Feed, play, pet, talk, sleep, and dress. The narrowest card has less room than six full-size buttons
/// need, so the row falls back to smaller ones instead of clipping the last.
struct PetActions: View {
    let pet: PetStore
    let startGame: (PetGame) -> Void
    let startChat: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row(buttonSize: 24)
            row(buttonSize: 20)
        }
    }

    private func row(buttonSize: CGFloat) -> some View {
        HStack(spacing: 4) {
            Button(action: pet.feed) { Image(systemName: "fork.knife") }
                .help("Feed")
                .accessibilityLabel("Feed")
            PetGameMenu(startGame: startGame)
            Button(action: pet.pet) { Image(systemName: "hand.raised") }
                .help("Pet")
                .accessibilityLabel("Pet")
            Button(action: startChat) { Image(systemName: "bubble.left") }
                .help("Talk")
                .accessibilityLabel("Talk")
            Button(action: pet.toggleSleep) {
                Image(systemName: pet.state.isSleeping ? "sun.max" : "moon.zzz")
                    .contentTransition(.symbolEffect(.replace))
            }
            .help(pet.state.isSleeping ? "Wake Up" : "Sleep")
            .accessibilityLabel(pet.state.isSleeping ? "Wake Up" : "Sleep")
            PetWardrobeMenu(pet: pet)
        }
        .buttonStyle(NotchIconButtonStyle(size: buttonSize))
    }
}

private struct PetGameMenu: View {
    let startGame: (PetGame) -> Void

    var body: some View {
        Menu {
            ForEach(PetGame.allCases) { game in
                Button { startGame(game) } label: { Label(game.title, systemImage: game.systemImage) }
            }
        } label: {
            Image(systemName: "gamecontroller")
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .help("Play a Game")
        .accessibilityLabel("Play a Game")
    }
}

/// Accessories the pet has unlocked; locked ones show the level they need.
private struct PetWardrobeMenu: View {
    let pet: PetStore

    var body: some View {
        let level = pet.state.level
        Menu {
            Button("Nothing") { pet.wear(nil) }
            ForEach(PetAccessory.allCases) { accessory in
                if accessory.isUnlocked(atLevel: level) {
                    Toggle(accessory.title, isOn: Binding(
                        get: { pet.state.accessory == accessory },
                        set: { pet.wear($0 ? accessory : nil) }
                    ))
                } else {
                    Button("\(accessory.title), from Level \(accessory.unlockLevel)") {}
                        .disabled(true)
                }
            }
        } label: {
            Image(systemName: "tshirt")
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .help("Accessories")
        .accessibilityLabel("Accessories")
    }
}
