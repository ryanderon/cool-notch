import Foundation

/// The pet's three stats at one moment, 0…100.
struct PetStats: Equatable {
    let hunger: Double
    let happiness: Double
    let energy: Double

    init(state: PetState, at date: Date) {
        hunger = state.hungerLevel(at: date)
        happiness = state.happinessLevel(at: date)
        energy = state.energyLevel(at: date)
    }
}

/// One row on the pet's card.
enum PetNeed: CaseIterable, Identifiable {
    case food
    case fun
    case energy

    /// Below this a need is urgent: its bar switches from the accent to the signal color. It is the same
    /// level at which the pet starts to look hungry.
    static let criticalLevel = PetState.hungryThreshold

    var id: Self { self }

    var title: String {
        switch self {
        case .food: "Food"
        case .fun: "Fun"
        case .energy: "Energy"
        }
    }

    func level(in stats: PetStats) -> Double {
        switch self {
        case .food: stats.hunger
        case .fun: stats.happiness
        case .energy: stats.energy
        }
    }

    func isCritical(in stats: PetStats) -> Bool {
        level(in: stats) < Self.criticalLevel
    }
}

/// One short line under the pet's name saying what it is up to, so its animations are never a riddle.
enum PetStatusLine {
    static func text(for animation: PetAnimation?) -> String {
        switch animation {
        case nil: "Wandered off"
        case .idle: "Hanging out"
        case .walk: "Out for a walk"
        case .play: "Playing"
        case .hungry: "Wants food"
        case .sad: "Feeling low"
        case .sleep: "Asleep"
        case .groove: "Listening along"
        case .eat: "Eating"
        case .love: "Feeling loved"
        case .startled: "Startled"
        case .watch: "Watching Claude work"
        case .worried: "Claude needs you"
        case .cheer: "Claude finished"
        case .rainyIdle: "Keeping dry"
        }
    }
}
