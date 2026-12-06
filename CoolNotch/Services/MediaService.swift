import AppKit
import Observation
import OSLog

/// Groups of players the user can turn on in Settings.
enum MediaPlayerGroup: String, Codable, CaseIterable, Identifiable {
    case spotify
    case appleMusic
    case browsers

    var id: Self { self }

    var title: String {
        switch self {
        case .spotify: "Spotify"
        case .appleMusic: "Apple Music"
        case .browsers: "Browsers (YouTube, SoundCloud, …)"
        }
    }
}

/// Now-playing state across every enabled player. Spotify and Apple Music are event-driven; browsers are
/// polled and only while `isBrowserPollingAllowed`. Artwork is fetched once per track change, and only one
/// track's artwork is ever kept.
@Observable
final class MediaService {
    private(set) var nowPlaying: NowPlaying?
    private(set) var artwork: ProcessedArtwork?

    @ObservationIgnored var playbackDidChange: ((PlaybackUpdate) -> Void)?
    @ObservationIgnored var trackDidChange: (() -> Void)?

    /// Browser polling stops while the screen is locked or asleep.
    @ObservationIgnored var isBrowserPollingAllowed = true {
        didSet { updateBrowserPolling() }
    }

    @ObservationIgnored private var sources: [MediaPlayerGroup: MediaPlayerSource] = [:]
    @ObservationIgnored private var arbiter = NowPlayingArbiter()
    @ObservationIgnored private var artworkTask: Task<Void, Never>?

    var isRunning: Bool { !sources.isEmpty }

    func start(_ groups: Set<MediaPlayerGroup>) {
        for group in MediaPlayerGroup.allCases where groups.contains(group) && sources[group] == nil {
            let source = Self.makeSource(for: group)
            source.updateDidArrive = { [weak self] update, player in self?.receive(update, from: player) }
            sources[group] = source
            if group != .browsers {
                source.start()
            }
        }
        updateBrowserPolling()
    }

    func stop() {
        sources.values.forEach { $0.stop() }
        sources = [:]
        arbiter.removeAll()
        artworkTask?.cancel()
        artworkTask = nil
        nowPlaying = nil
        artwork = nil
    }

    func perform(_ command: MediaCommand) {
        guard let track = nowPlaying, let source = source(for: track.source) else { return }
        do {
            try source.perform(command, on: track)
        } catch {
            Logger.services.error("\(track.source.title, privacy: .public) command failed: \(String(describing: error), privacy: .public)")
            return
        }
        // Players do not all announce a seek, so the new position is taken as read once the command went through.
        if case .seek(let position) = command, let current = nowPlaying, current.trackID == track.trackID {
            nowPlaying = current.seeking(to: position, at: Date())
        }
    }

    /// Also used by demo mode to show a sample track without any player.
    func apply(_ update: PlaybackUpdate, artwork demoArtwork: ProcessedArtwork? = nil) {
        let previous = nowPlaying
        switch update {
        case .playing(let track), .paused(let track):
            nowPlaying = track
            if track.trackID != previous?.trackID {
                replaceArtwork(for: track, with: demoArtwork)
                trackDidChange?()
            }
        case .stopped:
            artworkTask?.cancel()
            nowPlaying = nil
            artwork = nil
        }
        playbackDidChange?(update)
    }

    /// Only the chosen track's changes reach the rest of the app; other players are remembered in the arbiter.
    private func receive(_ update: PlaybackUpdate, from player: MediaPlayer) {
        arbiter.receive(update, from: player)
        guard let track = arbiter.nowPlaying else {
            if nowPlaying != nil {
                apply(.stopped)
            }
            return
        }
        guard track.differsNoticeably(from: nowPlaying) else { return }
        apply(track.isPlaying ? .playing(track) : .paused(track))
    }

    private func updateBrowserPolling() {
        guard let browsers = sources[.browsers] else { return }
        if isBrowserPollingAllowed {
            browsers.start()
        } else {
            browsers.stop()
        }
    }

    private func source(for player: MediaPlayer) -> MediaPlayerSource? {
        switch player {
        case .spotify: sources[.spotify]
        case .appleMusic: sources[.appleMusic]
        case .safari, .chrome, .arc, .edge, .brave: sources[.browsers]
        }
    }

    private static func makeSource(for group: MediaPlayerGroup) -> MediaPlayerSource {
        switch group {
        case .spotify: SpotifySource()
        case .appleMusic: AppleMusicSource()
        case .browsers: BrowserMediaSource()
        }
    }

    private func replaceArtwork(for track: NowPlaying, with demoArtwork: ProcessedArtwork?) {
        artworkTask?.cancel()
        artwork = demoArtwork
        guard demoArtwork == nil, let source = source(for: track.source) else { return }
        let location: ArtworkLocation?
        do {
            location = try source.artwork(for: track)
        } catch {
            Logger.services.error("Artwork unavailable: \(String(describing: error), privacy: .public)")
            return
        }
        guard let location else { return }
        artworkTask = Task { [weak self] in
            await self?.loadArtwork(from: location, trackID: track.trackID)
        }
    }

    private func loadArtwork(from location: ArtworkLocation, trackID: String) async {
        do {
            let data = switch location {
            case .url(let url): try await URLSession.shared.data(from: url).0
            case .data(let data): data
            }
            let processed = try await Task.detached(priority: .utility) {
                try ArtworkProcessor.process(data)
            }.value
            guard !Task.isCancelled, nowPlaying?.trackID == trackID else { return }
            artwork = processed
        } catch {
            guard !Task.isCancelled else { return }
            Logger.services.error("Artwork load failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
