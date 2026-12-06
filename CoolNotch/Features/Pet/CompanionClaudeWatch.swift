import Foundation

/// A moment in a Claude Code session that the companions react to once.
enum CompanionCue: Equatable {
    case claudeNeedsPermission
    case claudeFinished
}

/// What the eyes and the pet take from the Claude Code sessions. Pure: the session list goes in, and out come
/// the standing attention (for as long as a session is in that phase) and a cue for each new moment.
struct CompanionClaudeWatch: Equatable {
    private var phases: [String: ClaudeCodeStatus.Phase] = [:]

    /// Waiting for permission outranks working; with neither, the pet has nothing to watch.
    static func attention(for sessions: [ClaudeCodeStatus]) -> PetAttention {
        if sessions.contains(where: { $0.phase == .needsPermission }) { return .worriedForClaude }
        if sessions.contains(where: { $0.phase == .working }) { return .watchingClaude }
        return .none
    }

    /// Remembers the sessions and returns the cue earned by a session entering a phase it was not in before.
    /// A request for permission wins when two sessions change at once, because it needs the user.
    mutating func cue(afterChangeTo sessions: [ClaudeCodeStatus]) -> CompanionCue? {
        let previous = phases
        phases = Dictionary(sessions.map { ($0.sessionID, $0.phase) }) { _, latest in latest }
        let entered = sessions.filter { previous[$0.sessionID] != $0.phase }.map(\.phase)
        if entered.contains(.needsPermission) { return .claudeNeedsPermission }
        if entered.contains(.finished) { return .claudeFinished }
        return nil
    }
}
