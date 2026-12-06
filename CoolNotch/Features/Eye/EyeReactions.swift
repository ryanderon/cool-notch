import Foundation

/// What the eyes do on their own while the cursor stays still: get bored once, then fall asleep.
enum EyeIdlePhase: Equatable {
    case awake
    case bored
    case asleep

    static let boredDelay: TimeInterval = 10
    static let sleepDelay: TimeInterval = 30

    /// Late at night the eyes skip boredom and doze off twice as fast.
    static let lateNightSleepDelay: TimeInterval = 15

    func next(secondsSinceCursorMoved seconds: TimeInterval, sleepsWhenIdle: Bool, isLateNight: Bool) -> EyeIdlePhase {
        let sleepDelay = isLateNight ? Self.lateNightSleepDelay : Self.sleepDelay
        if sleepsWhenIdle && seconds >= sleepDelay { return .asleep }
        if self == .awake && !isLateNight && seconds >= Self.boredDelay { return .bored }
        return self
    }

    /// 23:00 to 05:00 local time.
    static func isLateNight(hour: Int) -> Bool {
        hour >= 23 || hour < 5
    }
}

/// How the eyes respond to things happening on the Mac. Reactions that happen while the eyes are hidden
/// (a live activity usually covers them) wait until they are visible again, unless they have gone stale.
struct EyeReactionQueue: Equatable {
    static let freshness: TimeInterval = 20

    private(set) var pending: EyeExpression?
    private var postedAt: Date?

    static func expression(for reason: BatteryEvent.Reason) -> EyeExpression {
        switch reason {
        case .pluggedIn: .happy
        case .unplugged: .surprised
        case .low: .tired
        }
    }

    /// The eyes notice the notch glowing: worry for something urgent, a smile for something finished.
    static func expression(for tone: AttentionPulse.Tone) -> EyeExpression {
        switch tone {
        case .signal: .worried
        case .accent: .happy
        }
    }

    static func expression(for cue: CompanionCue) -> EyeExpression {
        switch cue {
        case .claudeNeedsPermission: .worried
        case .claudeFinished: .happy
        }
    }

    /// Headphones arriving are good news; other devices only get a glance of surprise.
    static func expression(for event: BluetoothDeviceEvent) -> EyeExpression? {
        guard event.isConnected else { return nil }
        return event.deviceKind == .headphones ? .happy : .surprised
    }

    mutating func hold(_ expression: EyeExpression, at date: Date) {
        pending = expression
        postedAt = date
    }

    /// Hands out the waiting reaction once and forgets it.
    mutating func take(at date: Date) -> EyeExpression? {
        defer {
            pending = nil
            postedAt = nil
        }
        guard let pending, let postedAt, date.timeIntervalSince(postedAt) <= Self.freshness else { return nil }
        return pending
    }
}

/// A standing look layered over cursor following for as long as its cause lasts. It is a still pose, not an
/// animation, so holding it costs nothing.
enum EyeMood: Equatable {
    case calm
    /// A Claude Code session is waiting for permission: the eyes stay wide until it is answered.
    case concerned

    static func mood(for attention: PetAttention) -> EyeMood {
        attention == .worriedForClaude ? .concerned : .calm
    }

    func applied(to look: EyeAppearance) -> EyeAppearance {
        guard self == .concerned else { return look }
        var concerned = look
        concerned.scale = 1.08
        concerned.pupilScale = 0.75
        concerned.roundness = 0.4
        return concerned
    }
}
