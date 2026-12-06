import Foundation

enum MediaCommand: Equatable {
    case playPause
    case nextTrack
    case previousTrack
    /// Jump to a position in the current track, in seconds from its start.
    case seek(to: TimeInterval)
}

extension NowPlaying {
    /// Every source can move the playhead, but only inside a track of known length: a live stream has
    /// nothing to scrub through.
    var canSeek: Bool { duration.isFinite && duration > 0 }

    /// The position a drag to `fraction` of the bar asks for.
    func seekPosition(atFraction fraction: Double) -> TimeInterval {
        guard canSeek else { return 0 }
        return min(max(fraction, 0), 1) * duration
    }

    /// The same track as it stands right after a seek, so the bar follows the knob at once instead of
    /// waiting for the player to report back.
    func seeking(to newPosition: TimeInterval, at date: Date) -> NowPlaying {
        var track = NowPlaying(
            trackID: trackID,
            title: title,
            artist: artist,
            album: album,
            duration: duration,
            isPlaying: isPlaying,
            position: canSeek ? min(max(newPosition, 0), duration) : position,
            positionDate: date
        )
        track.source = source
        track.artworkURL = artworkURL
        return track
    }
}
