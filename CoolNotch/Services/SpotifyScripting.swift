import AppKit

/// The only place CoolNotch talks to Spotify with Apple Events. Scripts run on demand (a button press,
/// a gesture, once per track change for artwork, once at launch) and never on a schedule,
/// because every call wakes Spotify.
enum SpotifyScripting {
    static let bundleIdentifier = MediaPlayer.spotify.bundleIdentifier

    static var isRunning: Bool { AppleScriptRunner.isRunning(bundleIdentifier) }

    static func perform(_ command: MediaCommand) throws {
        _ = try AppleScriptRunner.run(PlayerScript.source(for: command, applicationName: "Spotify"))
    }

    static func artworkURL() throws -> URL? {
        guard isRunning else { throw AppleScriptError.notRunning }
        let result = try AppleScriptRunner.run("tell application \"Spotify\" to artwork url of current track")
        return result.stringValue.flatMap(URL.init(string:))
    }

    /// Reads the same fields the playback notification carries, in the same units.
    static func currentPlayback(at date: Date) throws -> PlaybackUpdate {
        guard isRunning else { throw AppleScriptError.notRunning }
        let result = try AppleScriptRunner.run("""
            tell application "Spotify"
                set t to current track
                return {player state as string, id of t, name of t, artist of t, album of t, duration of t, player position}
            end tell
            """)
        guard result.numberOfItems == 7 else { throw AppleScriptError.unexpectedResult }
        let state = result.atIndex(1)?.stringValue ?? "stopped"
        let userInfo: [AnyHashable: Any] = [
            "Player State": state.capitalized,
            "Track ID": result.atIndex(2)?.stringValue as Any,
            "Name": result.atIndex(3)?.stringValue as Any,
            "Artist": result.atIndex(4)?.stringValue as Any,
            "Album": result.atIndex(5)?.stringValue as Any,
            "Duration": NSNumber(value: result.atIndex(6)?.int32Value ?? 0),
            "Playback Position": NSNumber(value: result.atIndex(7)?.doubleValue ?? 0)
        ]
        return SpotifyPlaybackParser.update(from: userInfo, receivedAt: date)
    }
}
