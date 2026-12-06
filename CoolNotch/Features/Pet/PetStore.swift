import Foundation
import Observation
import OSLog
import UserNotifications

/// A short one-off animation the pet plays in response to something.
enum PetReaction: Equatable {
    case eating
    case petted
    case startled
    case leveledUp
    /// A Claude Code session just finished.
    case cheering
}

/// The living pet: its persisted state plus the actions from the nook card. Stats are computed on demand
/// from timestamps; the only scheduled thing is a system notification for "pet is hungry", never a timer.
@Observable
final class PetStore {
    private static let hungerNotificationID = "CoolNotch.pet.hungry"

    private(set) var state: PetState
    private(set) var reaction: PetReaction?

    @ObservationIgnored private let document: LocalDocument<PetState>
    @ObservationIgnored private let settings: PetSettings
    @ObservationIgnored private var reactionReset: Task<Void, Never>?
    @ObservationIgnored private var fellAsleepWithMac = false

    /// False for the demo pet, which must not notify the user about a pet that is not theirs.
    @ObservationIgnored var schedulesHungerAlerts = true

    /// Called when the pet is fed, petted, or played with; the eyes smile along.
    @ObservationIgnored var didReceiveCare: (() -> Void)?

    init(document: LocalDocument<PetState>, settings: PetSettings) {
        self.document = document
        self.settings = settings
        state = document.load(default: .newborn(at: Date()))
    }

    func feed() {
        care(showing: .eating) { $0.feed(at: $1) }
    }

    func play(reward: Double) {
        care(showing: .petted) { $0.play(at: $1, reward: reward) }
    }

    func pet() {
        care(showing: .petted) { $0.pet(at: $1) }
    }

    func toggleSleep() {
        fellAsleepWithMac = false
        if state.isSleeping {
            update { $0.wakeUp(at: $1) }
        } else {
            update { $0.fallAsleep(at: $1) }
        }
    }

    func wear(_ accessory: PetAccessory?) {
        update { state, _ in state.wear(accessory) }
    }

    func musicTrackDidChange() {
        update { $0.listenToMusic(at: $1) }
    }

    func fileWasDropped() {
        react(.startled)
    }

    /// The notch glowed for something urgent (a timer ended, Claude asks for permission).
    func attentionWasRequested() {
        guard isAwakeAtHome else { return }
        react(.startled)
    }

    func claudeDidFinish() {
        guard isAwakeAtHome else { return }
        react(.cheering)
    }

    /// A sleeping pet sleeps through what happens in the app, and one that ran away is not there to see it.
    private var isAwakeAtHome: Bool {
        !state.isSleeping && !state.hasRunAway(at: Date())
    }

    /// The pet naps with the Mac, and wakes with it unless the user had put it to bed themselves.
    func macWillSleep() {
        guard !state.isSleeping else { return }
        fellAsleepWithMac = true
        update { $0.fallAsleep(at: $1) }
    }

    func macDidWake() {
        guard fellAsleepWithMac else { return }
        fellAsleepWithMac = false
        update { $0.wakeUp(at: $1) }
    }

    func requestNotificationPermission() async {
        do {
            _ = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        } catch {
            Logger.app.error("Notification permission failed: \(error.localizedDescription, privacy: .public)")
        }
        rescheduleHungerNotification()
    }

    /// Replaces any pending alert with one at the exact moment hunger crosses the threshold.
    func rescheduleHungerNotification() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.hungerNotificationID])
        guard schedulesHungerAlerts, settings.isEnabled, settings.hungerNotifications, let type = settings.type,
              let alertDate = state.hungerAlertDate(from: Date()) else { return }
        let content = UNMutableNotificationContent()
        content.title = "Your \(type.title.lowercased()) is hungry"
        content.body = "Open the notch and give it something to eat."
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(alertDate.timeIntervalSinceNow, 1), repeats: false)
        center.add(UNNotificationRequest(identifier: Self.hungerNotificationID, content: content, trigger: trigger))
    }

    func flushPendingSave() {
        document.flush()
    }

    func cancelHungerNotification() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.hungerNotificationID])
    }

    /// A level gained through care is celebrated instead of the usual reaction; it may unlock an accessory.
    private func care(showing reaction: PetReaction, change: (inout PetState, Date) -> Void) {
        let previousLevel = state.level
        update(change)
        react(state.level > previousLevel ? .leveledUp : reaction)
        didReceiveCare?()
    }

    private func update(_ change: (inout PetState, Date) -> Void) {
        change(&state, Date())
        document.scheduleSave(state)
        rescheduleHungerNotification()
    }

    /// Reactions end on their own after a moment; the task is the stop point for the animation.
    private func react(_ newReaction: PetReaction) {
        reaction = newReaction
        reactionReset?.cancel()
        reactionReset = Task { [weak self] in
            do {
                try await Task.sleep(for: .seconds(1.5))
            } catch {
                return // Replaced by a newer reaction.
            }
            self?.reaction = nil
        }
    }
}
