import Foundation
import Observation

/// What decides which pet exists and how it is drawn: a new species or palette means a new sprite sheet,
/// and entering or leaving demo mode means a different pet.
private struct PetRequest: Equatable {
    let type: PetType?
    let palette: LofiPaletteName
    let isDemo: Bool
}

/// The Eye and the Pet take part in what the rest of the app does. Everything here is an observation of
/// state that already exists (Claude sessions, the attention glow, the presentation); nothing polls.
extension AppModel {
    /// Loops that keep the companions in step with settings and with the app. They live for the app's
    /// lifetime and wake only when the value they read changes.
    func companionLifecycleObservations() -> [Task<Void, Never>] {
        petLifecycleObservations() + companionReactionObservations()
    }

    private func petLifecycleObservations() -> [Task<Void, Never>] {
        let pet = settings.pet
        let theme = settings.theme
        let general = settings.general
        return [
            Task { [weak self] in
                var wasDemo: Bool?
                for await request in Observations({
                    PetRequest(type: pet.activeType, palette: theme.palette, isDemo: general.demoMode)
                }) {
                    if let wasDemo, wasDemo != request.isDemo {
                        self?.updatePetCompanion(type: nil)
                    }
                    wasDemo = request.isDemo
                    self?.updatePetCompanion(type: request.type)
                }
            },
            Task { [weak self] in
                for await _ in Observations({ pet.hungerNotifications }) {
                    self?.petCompanion?.store.rescheduleHungerNotification()
                }
            }
        ]
    }

    private func companionReactionObservations() -> [Task<Void, Never>] {
        let eye = settings.eye
        let coordinator = coordinator
        let claude = claude
        return [
            Task { [weak self] in
                var watch = CompanionClaudeWatch()
                for await sessions in Observations({ claude.sessions }) {
                    guard let cue = watch.cue(afterChangeTo: sessions) else { continue }
                    self?.react(to: cue)
                }
            },
            Task { [weak self] in
                // A still look, so it follows its cause (and its setting) directly instead of a one-time cue.
                for await mood in Observations({
                    eye.reactsToActivity ? EyeMood.mood(for: CompanionClaudeWatch.attention(for: claude.sessions))
                        : .calm
                }) {
                    self?.eyeTracker.mood = mood
                }
            },
            Task { [weak self] in
                for await pulse in Observations({ coordinator.attention }) {
                    guard let pulse else { continue }
                    self?.attentionWasRequested(pulse.tone)
                }
            }
        ]
    }

    // MARK: What the companions see

    /// The eyes are watched only while the notch is visible and the teleprompter is closed: while the user
    /// reads to the camera, nothing next to it may move, so the tracker keeps no monitor and plays nothing.
    var areEyesWatched: Bool {
        isNotchVisibleToUser && coordinator.presentation != .teleprompter
    }

    /// The palette the companions are drawn in.
    var companionPalette: LofiPalette {
        .named(settings.theme.palette)
    }

    var eyeColors: EyeColors {
        EyeColors(palette: companionPalette, tint: settings.eye.tint)
    }

    /// What the pet notices from its wing of the closed notch. Rain only falls in the open nook.
    var petSurroundingsOnNotch: PetSurroundings {
        PetSurroundings(
            attention: settings.pet.watchesClaude ? CompanionClaudeWatch.attention(for: claude.sessions) : .none,
            isMusicPlaying: settings.pet.listensToMusic && media.nowPlaying?.isPlaying == true
        )
    }

    var petSurroundingsInNook: PetSurroundings {
        var surroundings = petSurroundingsOnNotch
        surroundings.isRaining = settings.pet.usesUmbrellaInRain && settings.theme.showsRain
        return surroundings
    }

    // MARK: Reactions

    private func react(to cue: CompanionCue) {
        if settings.eye.reactsToActivity {
            eyeTracker.react(with: EyeReactionQueue.expression(for: cue))
        }
        if cue == .claudeFinished && settings.pet.watchesClaude {
            petCompanion?.store.claudeDidFinish()
        }
    }

    /// The notch glowed. The pet only jumps at the urgent tone; the eyes have a look for both.
    private func attentionWasRequested(_ tone: AttentionPulse.Tone) {
        if settings.eye.reactsToActivity {
            eyeTracker.react(with: EyeReactionQueue.expression(for: tone))
        }
        if tone == .signal {
            petCompanion?.store.attentionWasRequested()
        }
    }

    // MARK: Pet lifecycle

    /// Keeps the pet's state across a species or palette change; only the sprites are redrawn.
    private func updatePetCompanion(type: PetType?) {
        guard let type else {
            petCompanion?.store.flushPendingSave()
            petCompanion?.store.cancelHungerNotification()
            petCompanion = nil
            return
        }
        let palette = companionPalette
        if let sprites = petCompanion?.sprites, sprites.type == type, sprites.lofi == palette { return }
        let isNewPet = petCompanion == nil
        let store = petCompanion?.store ?? makePetStore()
        let eyeTracker = eyeTracker
        store.didReceiveCare = { eyeTracker.play(.happy) }
        petCompanion = PetCompanion(store: store, sprites: PetSpriteSheet(type: type, lofi: palette))
        if isNewPet && store.schedulesHungerAlerts {
            Task { await store.requestNotificationPermission() }
        } else {
            // The alert names the species.
            store.rescheduleHungerNotification()
        }
    }

    /// In demo mode the pet is a well-kept sample saved to a throwaway file and it never schedules an alert,
    /// so a screenshot does not show a runaway and trying things out leaves the real pet alone.
    private func makePetStore() -> PetStore {
        guard settings.general.demoMode else {
            return PetStore(document: petDocument, settings: settings.pet)
        }
        let fileURL = URL.temporaryDirectory.appending(path: "CoolNotch-demo-pet-\(UUID().uuidString).json")
        let store = PetStore(document: LocalDocument(store: JSONFileStore(fileURL: fileURL)), settings: settings.pet)
        store.schedulesHungerAlerts = false
        return store
    }
}
