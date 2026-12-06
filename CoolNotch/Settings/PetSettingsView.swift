import SwiftUI

struct PetSettingsView: View {
    @Environment(AppModel.self) private var model
    @Bindable var pet: PetSettings

    var body: some View {
        Form {
            Section {
                Toggle("Enable Pet", isOn: $pet.isEnabled)
            } footer: {
                Text("A pet that lives in your notch. Feed it and play with it from the nook; it never dies, "
                    + "but it may wander off if neglected.")
            }
            speciesSection
            behaviorSection
            Section {
                Toggle("Notify me when my pet is hungry", isOn: $pet.hungerNotifications)
                Stepper(value: $pet.cardWidth, in: PetSettings.cardWidthRange) {
                    LabeledContent("Card width in the nook", value: "\(pet.cardWidth) cells")
                }
            }
            .disabled(!pet.isEnabled)
        }
        .formStyle(.grouped)
    }

    private var speciesSection: some View {
        Section {
            HStack(spacing: 12) {
                ForEach(PetType.allCases) { type in
                    PetChoice(type: type, isSelected: pet.type == type, liveSprites: liveSprites(for: type)) {
                        pet.type = type
                    }
                }
            }
            .frame(maxWidth: .infinity)
        } header: {
            Text("Choose your pet")
        } footer: {
            Text("The blob is made of your palette's accent color, and whatever a pet holds follows the "
                + "palette too.")
        }
        .disabled(!pet.isEnabled)
    }

    private var behaviorSection: some View {
        Section {
            Toggle("Watch Claude Code work", isOn: $pet.watchesClaude)
            Toggle("Put on headphones when music plays", isOn: $pet.listensToMusic)
            Toggle("Open an umbrella when it rains in the nook", isOn: $pet.usesUmbrellaInRain)
        } header: {
            Text("Around the app")
        } footer: {
            Text("While Claude Code works your pet watches the notch, it worries when Claude waits for "
                + "permission, and it hops when a session finishes. Rain is the Theme setting "
                + "\"Rain behind the open nook\".")
        }
        .disabled(!pet.isEnabled)
    }

    /// The enabled pet already has its frames rendered; its tile plays them instead of a still.
    private func liveSprites(for type: PetType) -> PetSpriteSheet? {
        guard let sprites = model.petCompanion?.sprites, sprites.type == type else { return nil }
        return sprites
    }
}

/// One species on the notch's black, in the active palette. The chosen, enabled pet breathes and blinks
/// while the Settings window is the key window; every other tile is a single still frame.
private struct PetChoice: View {
    @Environment(AppModel.self) private var model
    @Environment(\.controlActiveState) private var controlActiveState
    let type: PetType
    let isSelected: Bool
    let liveSprites: PetSpriteSheet?
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            VStack(spacing: 6) {
                sprite.frame(width: 56, height: 56)
                Text(type.title)
            }
            .padding(10)
            .background(
                Color(cgColor: EyeColor.notchBlack).opacity(isSelected ? 1 : 0.85),
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private var sprite: some View {
        if let liveSprites {
            // The same outfit the notch shows: the sheet caches one outfit, and asking for another here would
            // make the two views re-render each other's frames.
            PetSpriteView(
                frames: liveSprites.frames(for: .idle, wearing: model.petCompanion?.store.state.accessory),
                isAnimating: controlActiveState == .key
            )
        } else if let image = PetSpriteRenderer.render(type, pose: PetPose(eyes: .happy), lofi: model.companionPalette) {
            Image(decorative: image, scale: 1)
                .resizable()
                .interpolation(.none)
        }
    }
}
