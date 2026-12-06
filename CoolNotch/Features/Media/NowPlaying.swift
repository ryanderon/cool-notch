import Foundation

/// An app CoolNotch can read now-playing information from.
enum MediaPlayer: String, Codable, CaseIterable, Identifiable {
    case spotify
    case appleMusic
    case safari
    case chrome
    case arc
    case edge
    case brave

    var id: Self { self }

    static let browsers: [MediaPlayer] = [.safari, .chrome, .arc, .edge, .brave]

    var isBrowser: Bool { Self.browsers.contains(self) }

    var title: String {
        switch self {
        case .spotify: "Spotify"
        case .appleMusic: "Apple Music"
        case .safari: "Safari"
        case .chrome: "Google Chrome"
        case .arc: "Arc"
        case .edge: "Microsoft Edge"
        case .brave: "Brave"
        }
    }

    var bundleIdentifier: String {
        switch self {
        case .spotify: "com.spotify.client"
        case .appleMusic: "com.apple.Music"
        case .safari: "com.apple.Safari"
        case .chrome: "com.google.Chrome"
        case .arc: "company.thebrowser.Browser"
        case .edge: "com.microsoft.edgemac"
        case .brave: "com.brave.Browser"
        }
    }
}

struct NowPlaying: Equatable {
    let trackID: String
    let title: String
    let artist: String
    let album: String
    let duration: TimeInterval
    let isPlaying: Bool
    var source = MediaPlayer.spotify
    /// Browsers report artwork as a URL in the page's media session; the players are asked separately.
    var artworkURL: URL?

    /// Spotify reports the position only when something changes; elapsed time is derived from it on demand.
    let position: TimeInterval
    let positionDate: Date

    func elapsed(at date: Date) -> TimeInterval {
        guard isPlaying else { return position }
        let advanced = position + date.timeIntervalSince(positionDate)
        // A live stream reports no duration; clamping to zero would freeze its clock at 0:00.
        return duration > 0 ? min(advanced, duration) : advanced
    }

    /// Players leave the title empty for some podcasts and local files.
    var displayTitle: String { title.isEmpty ? "Unknown Title" : title }

    /// Browser tabs often report no artist; the app the sound comes from is the next best answer.
    var displayArtist: String {
        guard artist.isEmpty else { return artist }
        return source.isBrowser ? source.title : "Unknown Artist"
    }

    /// Polled players report the same track over and over; only a new track, a play/pause change, or a
    /// seek is worth passing on.
    func differsNoticeably(from other: NowPlaying?) -> Bool {
        guard let other else { return true }
        let isSameTrack = trackID == other.trackID && title == other.title && artist == other.artist
            && isPlaying == other.isPlaying && source == other.source
        return !isSameTrack || abs(elapsed(at: positionDate) - other.elapsed(at: positionDate)) > 1.5
    }
}

enum PlaybackUpdate: Equatable {
    case playing(NowPlaying)
    case paused(NowPlaying)
    case stopped
}

/// Picks the one track the notch shows when several players report at once: whatever plays wins, and a
/// paused track stays until another player starts. Pure, so the rules are tested without any player.
struct NowPlayingArbiter: Equatable {
    private(set) var tracks: [MediaPlayer: NowPlaying] = [:]
    private(set) var current: MediaPlayer?

    var nowPlaying: NowPlaying? { current.flatMap { tracks[$0] } }

    mutating func receive(_ update: PlaybackUpdate, from player: MediaPlayer) {
        switch update {
        case .playing(let track):
            tracks[player] = track
            current = player
        case .paused(let track):
            tracks[player] = track
            if current == nil {
                current = player
            }
        case .stopped:
            tracks[player] = nil
            if current == player {
                current = tracks.first { $0.value.isPlaying }?.key ?? tracks.keys.first
            }
        }
    }

    mutating func removeAll() {
        tracks = [:]
        current = nil
    }
}

/// Parses the userInfo of Spotify's public `com.spotify.client.PlaybackStateChanged` distributed notification.
enum SpotifyPlaybackParser {
    static func update(from userInfo: [AnyHashable: Any], receivedAt date: Date) -> PlaybackUpdate {
        guard let state = userInfo["Player State"] as? String, state != "Stopped",
              let trackID = userInfo["Track ID"] as? String else {
            return .stopped
        }
        let isPlaying = state == "Playing"
        let nowPlaying = NowPlaying(
            trackID: trackID,
            title: userInfo["Name"] as? String ?? "",
            artist: userInfo["Artist"] as? String ?? "",
            album: userInfo["Album"] as? String ?? "",
            // Spotify reports the duration in milliseconds but the position in seconds.
            duration: number(userInfo["Duration"]) / 1000,
            isPlaying: isPlaying,
            position: number(userInfo["Playback Position"]),
            positionDate: date
        )
        return isPlaying ? .playing(nowPlaying) : .paused(nowPlaying)
    }

    private static func number(_ value: Any?) -> Double {
        (value as? NSNumber)?.doubleValue ?? 0
    }
}
