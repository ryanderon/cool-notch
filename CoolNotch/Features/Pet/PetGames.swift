import Foundation

/// The mini-games the pet can play from its card. Every game ends on its own and returns a fun reward.
enum PetGame: CaseIterable, Identifiable {
    case catchBall
    case petSays
    case quickPaws

    var id: Self { self }

    var title: String {
        switch self {
        case .catchBall: "Catch the Ball"
        case .petSays: "Pet Says"
        case .quickPaws: "Quick Paws"
        }
    }

    var systemImage: String {
        switch self {
        case .catchBall: "circle.circle"
        case .petSays: "square.grid.2x2"
        case .quickPaws: "bolt"
        }
    }
}

/// "Pet Says": repeat a growing sequence of four pads. Pure, so the rules are tested without a view.
struct PetSaysRound: Equatable {
    enum Outcome: Equatable {
        case correct
        case roundComplete
        case mistake
        case won
    }

    static let padCount = 4
    static let winningLength = 6
    static let rewardPerRound = 5.0

    private(set) var sequence: [Int]
    private(set) var position = 0

    init(firstPad: Int) {
        sequence = [firstPad]
    }

    /// Completed rounds so far; a mistake keeps the rounds already cleared.
    var clearedRounds: Int { sequence.count - 1 }

    var reward: Double { Double(clearedRounds) * Self.rewardPerRound + 5 }

    /// Checks one press against the sequence and advances through it.
    mutating func press(_ pad: Int) -> Outcome {
        guard pad == sequence[position] else { return .mistake }
        position += 1
        guard position == sequence.count else { return .correct }
        return sequence.count == Self.winningLength ? .won : .roundComplete
    }

    /// Adds the next pad for a new round and starts reading from the beginning again.
    mutating func extend(with pad: Int) {
        sequence.append(pad)
        position = 0
    }
}

/// "Quick Paws": tap as soon as the paw appears. Faster reactions earn more fun.
enum QuickPawsScoring {
    static let attempts = 3
    static let waitRange: ClosedRange<Double> = 1.0...2.8
    /// Reactions slower than this, or taps before the paw appeared, earn nothing.
    static let slowestReaction: TimeInterval = 1.0

    static func points(forReaction seconds: TimeInterval?) -> Double {
        guard let seconds, seconds >= 0, seconds < slowestReaction else { return 0 }
        return (10 * (1 - seconds / slowestReaction)).rounded()
    }

    static func reward(forReactions reactions: [TimeInterval?]) -> Double {
        reactions.map { points(forReaction: $0) }.reduce(5, +)
    }
}
