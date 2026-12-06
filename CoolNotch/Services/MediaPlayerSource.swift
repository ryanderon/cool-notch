import Foundation
import OSLog

/// Where a track's artwork can be fetched from.
enum ArtworkLocation: Equatable {
    case url(URL)
    case data(Data)
}

/// One kind of media app CoolNotch listens to. Spotify and Apple Music post system notifications; browsers
/// have no such signal and are polled, which is why they are opt-in.
protocol MediaPlayerSource: AnyObject {
    var updateDidArrive: ((PlaybackUpdate, MediaPlayer) -> Void)? { get set }
    func start()
    func stop()
    func perform(_ command: MediaCommand, on track: NowPlaying) throws
    func artwork(for track: NowPlaying) throws -> ArtworkLocation?
}

/// The AppleScript for a transport command. Spotify and Music name these identically, and both scripting
/// dictionaries list `player position` (seconds, real) as read-write.
enum PlayerScript {
    static func source(for command: MediaCommand, applicationName: String) -> String {
        "tell application \"\(applicationName)\" to \(verb(for: command))"
    }

    private static func verb(for command: MediaCommand) -> String {
        switch command {
        case .playPause: "playpause"
        case .nextTrack: "next track"
        case .previousTrack: "previous track"
        // Swift always prints a Double with a period, which is what AppleScript source expects.
        case .seek(let position): "set player position to \((max(position, 0) * 10).rounded() / 10)"
        }
    }
}

/// Spotify's public `PlaybackStateChanged` distributed notification; no polling.
final class SpotifySource: MediaPlayerSource {
    private static let playbackNotification = Notification.Name("com.spotify.client.PlaybackStateChanged")

    var updateDidArrive: ((PlaybackUpdate, MediaPlayer) -> Void)?
    private var observer: NSObjectProtocol?

    func start() {
        guard observer == nil else { return }
        observer = DistributedNotificationCenter.default().addObserver(
            forName: Self.playbackNotification, object: nil, queue: .main
        ) { [weak self] notification in
            let userInfo = notification.userInfo ?? [:]
            MainActor.assumeIsolated {
                self?.updateDidArrive?(SpotifyPlaybackParser.update(from: userInfo, receivedAt: Date()), .spotify)
            }
        }
        loadInitialPlayback()
    }

    func stop() {
        if let observer {
            DistributedNotificationCenter.default().removeObserver(observer)
        }
        observer = nil
    }

    func perform(_ command: MediaCommand, on track: NowPlaying) throws {
        try SpotifyScripting.perform(command)
    }

    func artwork(for track: NowPlaying) throws -> ArtworkLocation? {
        try SpotifyScripting.artworkURL().map(ArtworkLocation.url)
    }

    /// Spotify only posts on changes, so a song already playing at launch is read once via Apple Events.
    private func loadInitialPlayback() {
        guard SpotifyScripting.isRunning else { return }
        do {
            updateDidArrive?(try SpotifyScripting.currentPlayback(at: Date()), .spotify)
        } catch {
            Logger.services.info("No initial Spotify state: \(String(describing: error), privacy: .public)")
        }
    }
}

/// Apple Music posts `com.apple.Music.playerInfo` on every change. The notification is only used as a
/// trigger; the state itself is read with one short script, so it matches what Music shows.
final class AppleMusicSource: MediaPlayerSource {
    private static let playbackNotification = Notification.Name("com.apple.Music.playerInfo")
    private static let bundleIdentifier = MediaPlayer.appleMusic.bundleIdentifier

    var updateDidArrive: ((PlaybackUpdate, MediaPlayer) -> Void)?
    private var observer: NSObjectProtocol?

    func start() {
        guard observer == nil else { return }
        observer = DistributedNotificationCenter.default().addObserver(
            forName: Self.playbackNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.readPlayback() }
        }
        readPlayback()
    }

    func stop() {
        if let observer {
            DistributedNotificationCenter.default().removeObserver(observer)
        }
        observer = nil
    }

    func perform(_ command: MediaCommand, on track: NowPlaying) throws {
        _ = try AppleScriptRunner.run(PlayerScript.source(for: command, applicationName: "Music"))
    }

    func artwork(for track: NowPlaying) throws -> ArtworkLocation? {
        let result = try AppleScriptRunner.run("tell application \"Music\" to get raw data of artwork 1 of current track")
        return result.data.isEmpty ? nil : .data(result.data)
    }

    /// Never launches Music: the script only runs while it is already open.
    private func readPlayback() {
        guard AppleScriptRunner.isRunning(Self.bundleIdentifier) else {
            updateDidArrive?(.stopped, .appleMusic)
            return
        }
        do {
            let result = try AppleScriptRunner.run("""
                tell application "Music"
                    set s to player state as string
                    if s is "stopped" then return {s}
                    set t to current track
                    return {s, persistent ID of t, name of t, artist of t, album of t, duration of t, player position}
                end tell
                """)
            let fields = (1...max(result.numberOfItems, 1)).map { result.atIndex($0)?.stringValue }
            updateDidArrive?(AppleMusicPlaybackParser.update(fields: fields, receivedAt: Date()), .appleMusic)
        } catch {
            Logger.services.info("No Apple Music state: \(String(describing: error), privacy: .public)")
            updateDidArrive?(.stopped, .appleMusic)
        }
    }
}
