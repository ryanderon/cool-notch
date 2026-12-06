import Foundation

/// How one agent looks. Derived from its id alone, so a session keeps its character for as long as it
/// lives, and two sessions side by side are easy to tell apart.
struct ClaudeCharacterLook: Hashable {
    enum Coat: CaseIterable {
        case accent
        case positive
        case energy
        case glacier
        case mist
        case meadow
    }

    enum Crest: CaseIterable {
        case antenna
        case ears
        case tuft
        case cap
        case bare
    }

    let coat: Coat
    let crest: Crest

    init(coat: Coat, crest: Crest) {
        self.coat = coat
        self.crest = crest
    }

    /// FNV-1a over the id's bytes. `Hasher` is seeded per launch, and a character must not change its
    /// looks between two launches (or between two test runs).
    init(seed: String) {
        var hash: UInt64 = 0xCBF2_9CE4_8422_2325
        for byte in seed.utf8 {
            hash = (hash ^ UInt64(byte)) &* 0x0000_0100_0000_01B3
        }
        let coats = Coat.allCases
        let crests = Crest.allCases
        coat = coats[Int(hash % UInt64(coats.count))]
        crest = crests[Int((hash / UInt64(coats.count)) % UInt64(crests.count))]
    }
}

/// What a tool does, as far as a character can act it out.
enum ClaudeToolKind: Hashable {
    /// Between two tools: the model is writing or deciding.
    case thinking
    case terminal
    case writing
    case reading
    case web
    /// Handing work to a subagent.
    case delegating
    case other

    /// Names are the tool names Claude Code reports in hooks (code.claude.com/docs/en/tools-reference).
    init(tool: String?) {
        switch tool {
        case nil: self = .thinking
        case "Bash", "BashOutput", "KillShell": self = .terminal
        case "Edit", "Write", "MultiEdit", "NotebookEdit": self = .writing
        case "Read", "Glob", "Grep", "LS": self = .reading
        case "WebFetch", "WebSearch": self = .web
        case "Agent", "Task": self = .delegating
        default: self = .other
        }
    }
}

/// What a character is doing. One pose per thing the user may want to know at a glance.
enum ClaudeCharacterPose: Hashable {
    /// Open, with nothing asked of it yet.
    case resting
    case working(ClaudeToolKind)
    /// Hand up: it needs a permission.
    case asking
    /// It asked a question or stopped on an error, and waits for a reply.
    case waiting
    case done

    init(status: ClaudeCodeStatus) {
        switch status.phase {
        case .idle: self = .resting
        case .working: self = .working(ClaudeToolKind(tool: status.activeTool))
        case .needsPermission: self = .asking
        case .waitingForInput: self = .waiting
        case .finished: self = .done
        }
    }

    init(helper: ClaudeHelper) {
        self = .working(ClaudeToolKind(tool: helper.tool))
    }

    /// How the pose's frames play. Working loops for as long as the work lasts; a raised hand waves a few
    /// times and then holds still, because a permission can wait for hours; every other pose is one frame.
    var playback: SpritePlayback? {
        switch self {
        case .working: SpritePlayback(framesPerSecond: ClaudeCharacterArt.framesPerSecond, repeatCount: .infinity)
        case .asking: SpritePlayback(framesPerSecond: ClaudeCharacterArt.framesPerSecond, repeatCount: 6)
        case .resting, .waiting, .done: nil
        }
    }
}
