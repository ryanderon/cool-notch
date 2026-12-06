import Foundation

/// A short glow around the notch that says "look here" without stealing focus.
/// A new pulse gets a new `id`, so two events in a row each restart the glow.
struct AttentionPulse: Equatable {
    enum Tone: Equatable {
        /// Something finished or is ready (a Claude session is done).
        case accent
        /// Something needs the user now (a timer ended, Claude is waiting for permission).
        case signal
    }

    let id: UUID
    let tone: Tone
}
