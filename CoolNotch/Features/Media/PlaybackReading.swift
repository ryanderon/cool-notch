import Foundation

/// What the media widget's scrubber shows for a track at one moment.
struct PlaybackReading: Equatable {
    let elapsed: TimeInterval
    let duration: TimeInterval

    /// `date` may be a moment the clock captured just before the player reported a new position; the
    /// reading never runs behind that reported position.
    init(track: NowPlaying, at date: Date) {
        duration = track.duration.isFinite ? max(track.duration, 0) : 0
        let elapsed = max(track.elapsed(at: max(date, track.positionDate)), 0)
        self.elapsed = duration > 0 ? min(elapsed, duration) : elapsed
    }

    /// The reading while the knob is held at `fraction` of the bar: the times follow the drag, the track
    /// itself is only told once the drag ends.
    func scrubbed(toFraction fraction: Double) -> PlaybackReading {
        guard hasKnownDuration else { return self }
        return PlaybackReading(elapsed: min(max(fraction, 0), 1) * duration, duration: duration)
    }

    private init(elapsed: TimeInterval, duration: TimeInterval) {
        self.elapsed = elapsed
        self.duration = duration
    }

    /// Live streams report no duration; their bar stays empty.
    var hasKnownDuration: Bool { duration > 0 }

    var fraction: Double { hasKnownDuration ? elapsed / duration : 0 }

    var elapsedText: String { ClockText.minutesSeconds(elapsed) }

    var durationText: String { hasKnownDuration ? ClockText.minutesSeconds(duration) : "Live" }
}

extension NowPlaying {
    /// When the scrubber should redraw: every second from the reported position until the track ends.
    /// Nil while paused, so nothing ticks.
    var scrubberSchedule: TickSchedule? {
        guard isPlaying else { return nil }
        let remaining = duration > 0 ? max(duration - position, 0) : TimeInterval(24 * 3600)
        return TickSchedule(anchor: positionDate, end: positionDate.addingTimeInterval(remaining))
    }
}
