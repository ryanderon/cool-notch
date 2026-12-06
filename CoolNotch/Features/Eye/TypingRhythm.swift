import Foundation

/// Turns keystrokes into eye reactions: focused while typing fast, dizzy after a long sprint, skeptical after
/// a run of backspaces, a nod on Enter, and small reactions to save, undo, copy, and paste. Pure: every call
/// takes the time, so the rules are tested without a keyboard.
struct TypingRhythm: Equatable {
    /// About 70 words a minute.
    static let fastKeysPerSecond = 6.0
    /// Slower than this, a fast stretch is over.
    static let relaxedKeysPerSecond = 3.0
    static let window: TimeInterval = 2
    /// Typing fast for this long makes the eyes dizzy once.
    static let sprintDuration: TimeInterval = 15
    static let skepticalBackspaces = 5
    /// Enter often comes in bursts (a list, a chat); one nod per pause is enough.
    static let nodSpacing: TimeInterval = 1.5

    private(set) var isFast = false
    private var recentKeys: [Date] = []
    private var sprintStart: Date?
    private var backspaceStreak = 0
    private var lastNod: Date?

    func keysPerSecond(at date: Date) -> Double {
        Double(recentKeys.filter { date.timeIntervalSince($0) <= Self.window }.count) / Self.window
    }

    /// Records the key and returns the reaction it earns, if any.
    mutating func reaction(to key: TypedKey, at date: Date) -> EyeExpression? {
        switch key {
        case .character: characterTyped(at: date)
        case .backspace: backspaceTyped(at: date)
        case .enter: enterTyped(at: date)
        case .save: .pleased
        case .undo: .surprised
        case .copy, .paste: .glanceDown
        }
    }

    /// Called when the keyboard has been quiet for a moment; ends a fast stretch.
    mutating func settle(at date: Date) {
        guard keysPerSecond(at: date) < Self.relaxedKeysPerSecond else { return }
        isFast = false
        sprintStart = nil
    }

    private mutating func characterTyped(at date: Date) -> EyeExpression? {
        backspaceStreak = 0
        remember(date)
        let speed = keysPerSecond(at: date)
        if !isFast {
            guard speed >= Self.fastKeysPerSecond else { return nil }
            isFast = true
            sprintStart = date
            return .focused
        }
        if let sprintStart, date.timeIntervalSince(sprintStart) >= Self.sprintDuration {
            // A fresh sprint starts after the dizzy spell, so it can happen again later.
            self.sprintStart = date
            return .dizzy
        }
        return nil
    }

    private mutating func backspaceTyped(at date: Date) -> EyeExpression? {
        remember(date)
        backspaceStreak += 1
        return backspaceStreak == Self.skepticalBackspaces ? .skeptical : nil
    }

    private mutating func enterTyped(at date: Date) -> EyeExpression? {
        backspaceStreak = 0
        if let lastNod, date.timeIntervalSince(lastNod) < Self.nodSpacing { return nil }
        lastNod = date
        return .nod
    }

    private mutating func remember(_ date: Date) {
        recentKeys.append(date)
        recentKeys.removeAll { date.timeIntervalSince($0) > Self.window }
    }
}
