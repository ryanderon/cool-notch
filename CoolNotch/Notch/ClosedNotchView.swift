import SwiftUI

/// The resting notch. Clicking it opens the nook. With Eye or Pet on, each side of the physical notch gets a
/// small wing: eyes on both wings, the pet on the right; with both on, both eyes move to the left wing.
/// With only the Pet on, a content pet strolls from one wing to the other; a pet with something to do
/// (watching Claude, listening to music, asking for food) stays in its wing and does that.
struct ClosedNotchView: View {
    @Environment(AppModel.self) private var model
    let layout: NotchLayout

    var body: some View {
        HStack(spacing: 0) {
            if layout.hasCompanionWings {
                wing { leadingWing }
            }
            Color.clear.frame(width: layout.notchSize.width)
            if layout.hasCompanionWings {
                wing { trailingWing }
            }
        }
        .overlay {
            if let companion = model.petCompanion, walksBetweenWings {
                // Decoration only: a click anywhere on the closed notch must still open the nook.
                PetWingWalk(sprites: companion.sprites, accessory: companion.store.state.accessory,
                            wingWidth: NotchLayout.companionWingWidth, isAnimating: model.isNotchVisibleToUser)
                    .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { model.coordinator.open() }
    }

    private var showsEyes: Bool { model.settings.eye.isShownWhenClosed }
    private var eyeDiameter: CGFloat { min(layout.notchSize.height * 0.42, 12) }

    private var walksBetweenWings: Bool {
        guard layout.hasCompanionWings, !showsEyes, let pet = model.petCompanion?.store else { return false }
        return pet.currentAnimation(in: model.petSurroundingsOnNotch) == .idle
    }

    /// A wing keeps its width even when empty (e.g. while the pet walks), so the row always spans the
    /// whole closed notch; an empty view would drop the frame and collapse the row onto the camera housing.
    private func wing(@ViewBuilder content: () -> some View) -> some View {
        Color.clear
            .frame(width: NotchLayout.companionWingWidth)
            .overlay { content() }
    }

    @ViewBuilder
    private var leadingWing: some View {
        if showsEyes {
            if model.petCompanion != nil {
                EyePair(diameter: eyeDiameter)
            } else {
                EyeView(side: .left).frame(width: eyeDiameter, height: eyeDiameter)
            }
        }
    }

    @ViewBuilder
    private var trailingWing: some View {
        if let companion = model.petCompanion, !walksBetweenWings {
            PetAvatar(pet: companion.store, sprites: companion.sprites, surroundings: model.petSurroundingsOnNotch,
                      size: layout.notchSize.height - 4)
        } else if showsEyes {
            EyeView(side: .right).frame(width: eyeDiameter, height: eyeDiameter)
        }
    }
}

/// Eyes in the open panel's header (Eye "show when open").
struct HeaderCompanions: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if model.settings.eye.isShownWhenOpen {
            EyePair(diameter: 10)
        }
    }
}
