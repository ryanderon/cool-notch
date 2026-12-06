import Foundation

/// Parses the list Apple Music's script returns: state, persistent ID, name, artist, album, duration (s),
/// position (s). A stopped player returns only its state.
enum AppleMusicPlaybackParser {
    static func update(fields: [String?], receivedAt date: Date) -> PlaybackUpdate {
        guard fields.count == 7, let state = fields[0], state != "stopped", let trackID = fields[1] else {
            return .stopped
        }
        let isPlaying = state == "playing"
        var track = NowPlaying(
            trackID: trackID,
            title: fields[2] ?? "",
            artist: fields[3] ?? "",
            album: fields[4] ?? "",
            duration: number(fields[5]),
            isPlaying: isPlaying,
            position: number(fields[6]),
            positionDate: date
        )
        track.source = .appleMusic
        return isPlaying ? .playing(track) : .paused(track)
    }

    /// AppleScript may format reals with the user's decimal separator.
    private static func number(_ text: String?) -> Double {
        Double(text?.replacing(",", with: ".") ?? "") ?? 0
    }
}

/// Parses the JSON the page script returns for a browser tab playing audio or video.
enum BrowserMediaParser {
    private struct PageMedia: Decodable {
        let playing: Bool
        let title: String
        let artist: String
        let album: String
        let artwork: String
        let duration: Double
        let position: Double
        let url: String
    }

    /// An empty result means no media tab was found.
    static func update(json: String, from player: MediaPlayer, receivedAt date: Date) -> PlaybackUpdate {
        guard !json.isEmpty, let data = json.data(using: .utf8) else { return .stopped }
        let media: PageMedia
        do {
            media = try JSONDecoder().decode(PageMedia.self, from: data)
        } catch {
            return .stopped
        }
        var track = NowPlaying(
            trackID: media.url,
            title: media.title,
            artist: media.artist,
            album: media.album,
            duration: media.duration.isFinite ? media.duration : 0,
            isPlaying: media.playing,
            position: media.position,
            positionDate: date
        )
        track.source = player
        track.artworkURL = URL(string: media.artwork)
        return media.playing ? .playing(track) : .paused(track)
    }
}
