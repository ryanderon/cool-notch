import Foundation

/// Where a reading session stands. Every button and event maps one phase to the next, so the whole
/// session is a pure state machine.
enum TeleprompterPhase: Equatable {
    /// At the top of the script, waiting for play.
    case ready
    case countingDown(secondsLeft: Int)
    case scrolling
    case paused
    /// The last line reached the focus band.
    case finished

    static let countdownLength = 3

    /// The countdown or the scroll is running, so the play button offers to stop it.
    var isRunning: Bool {
        switch self {
        case .countingDown, .scrolling: true
        case .ready, .paused, .finished: false
        }
    }

    /// The play/pause button. Only a start from the top counts down; resuming mid-script is immediate.
    /// `countdownLength` of 0 skips the countdown.
    func toggled(countdownLength: Int) -> TeleprompterPhase {
        switch self {
        case .ready, .finished: countdownLength > 0 ? .countingDown(secondsLeft: countdownLength) : .scrolling
        case .countingDown: .ready
        case .scrolling: .paused
        case .paused: .scrolling
        }
    }

    /// One second of the countdown has passed.
    var ticked: TeleprompterPhase {
        guard case .countingDown(let secondsLeft) = self else { return self }
        return secondsLeft > 1 ? .countingDown(secondsLeft: secondsLeft - 1) : .scrolling
    }

    /// The panel was covered, hidden, or the reader walked away: nothing may keep running unseen.
    var interrupted: TeleprompterPhase {
        switch self {
        case .countingDown: .ready
        case .scrolling: .paused
        case .ready, .paused, .finished: self
        }
    }

    var motion: TeleprompterMotion {
        switch self {
        case .ready, .countingDown: .rewound
        case .scrolling: .rolling
        case .paused, .finished: .held
        }
    }
}

/// What the scrolling layer does in each phase.
enum TeleprompterMotion: Equatable {
    /// Back at the first line, still.
    case rewound
    case rolling
    /// Still, wherever it stopped.
    case held
}
