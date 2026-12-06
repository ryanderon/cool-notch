import AppKit
import OSLog

/// Reads media from browser tabs (YouTube, SoundCloud, Apple Music web, …) with a small page script run
/// through Apple Events. Browsers post no notification, so this is the one media source that polls: every
/// 2 s while a tab has media, every 5 s otherwise, and only while it is started (opt-in, user present) and a
/// supported browser is open. Each browser needs "Allow JavaScript from Apple Events" turned on.
final class BrowserMediaSource: MediaPlayerSource {
    private static let activeInterval: TimeInterval = 2
    private static let idleInterval: TimeInterval = 5

    var updateDidArrive: ((PlaybackUpdate, MediaPlayer) -> Void)?
    private var pollTimer: Timer?
    private var browsersWithMedia: Set<MediaPlayer> = []
    private var reportedFailures: Set<MediaPlayer> = []

    var isRunning: Bool { pollTimer != nil }

    func start() {
        guard pollTimer == nil else { return }
        poll()
    }

    func stop() {
        pollTimer?.invalidate()
        pollTimer = nil
        browsersWithMedia.forEach { updateDidArrive?(.stopped, $0) }
        browsersWithMedia = []
    }

    func perform(_ command: MediaCommand, on track: NowPlaying) throws {
        _ = try AppleScriptRunner.run(
            BrowserMediaScript.command(command, inTabAt: track.trackID, of: track.source), timeout: 1
        )
        poll()
    }

    func artwork(for track: NowPlaying) throws -> ArtworkLocation? {
        track.artworkURL.map(ArtworkLocation.url)
    }

    private func poll() {
        let now = Date()
        for browser in MediaPlayer.browsers {
            let update = currentUpdate(of: browser, at: now)
            if update == .stopped {
                guard browsersWithMedia.remove(browser) != nil else { continue }
            } else {
                browsersWithMedia.insert(browser)
            }
            updateDidArrive?(update, browser)
        }
        scheduleNextPoll()
    }

    private func currentUpdate(of browser: MediaPlayer, at date: Date) -> PlaybackUpdate {
        guard AppleScriptRunner.isRunning(browser.bundleIdentifier) else { return .stopped }
        do {
            let result = try AppleScriptRunner.run(BrowserMediaScript.scan(browser), timeout: 1)
            reportedFailures.remove(browser)
            return BrowserMediaParser.update(json: result.stringValue ?? "", from: browser, receivedAt: date)
        } catch {
            // Usually "Allow JavaScript from Apple Events" is off; logged once per browser, not every poll.
            if reportedFailures.insert(browser).inserted {
                Logger.services.info("\(browser.title, privacy: .public) media unavailable: \(String(describing: error), privacy: .public)")
            }
            return .stopped
        }
    }

    private func scheduleNextPoll() {
        pollTimer?.invalidate()
        let interval = browsersWithMedia.isEmpty ? Self.idleInterval : Self.activeInterval
        let timer = Timer(timeInterval: interval, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.poll() }
        }
        timer.tolerance = interval * 0.25
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
    }
}

/// The AppleScript and page JavaScript for browser media. Pure text builders, so they are easy to test.
enum BrowserMediaScript {
    /// Only tabs on these sites are asked, so a window full of tabs does not run the script everywhere.
    static let mediaHosts = [
        "youtube.com", "youtu.be", "soundcloud.com", "twitch.tv", "vimeo.com", "music.apple.com",
        "podcasts.apple.com", "open.spotify.com", "bandcamp.com", "tidal.com", "deezer.com", "mixcloud.com",
        "netflix.com", "primevideo.com", "disneyplus.com"
    ]

    /// Returns JSON for the first playing (or else the first paused) media element in the page.
    static let readMedia = """
        (() => { const all = [...document.querySelectorAll('video,audio')]; \
        const m = all.find(e => !e.paused) || all[0]; if (!m) return ''; \
        const s = navigator.mediaSession && navigator.mediaSession.metadata; \
        const art = s && s.artwork && s.artwork.length ? s.artwork[s.artwork.length - 1].src : ''; \
        return JSON.stringify({playing: !m.paused, title: (s && s.title) || document.title, \
        artist: (s && s.artist) || location.hostname, album: (s && s.album) || '', artwork: art, \
        duration: isFinite(m.duration) ? m.duration : 0, position: m.currentTime || 0, url: location.href}); })()
        """

    static func pageAction(for command: MediaCommand) -> String {
        let media = "const all = [...document.querySelectorAll('video,audio')]; const m = all.find(e => !e.paused) || all[0];"
        return switch command {
        case .playPause: "(() => { \(media) if (m) { m.paused ? m.play() : m.pause(); } })()"
        case .nextTrack: "(() => { const b = document.querySelector('.ytp-next-button'); if (b) { b.click(); return; } \(media) if (m && isFinite(m.duration)) { m.currentTime = m.duration; } })()"
        case .previousTrack: "(() => { \(media) if (m) { m.currentTime = 0; } })()"
        case .seek(let position):
            "(() => { \(media) if (m && isFinite(m.duration)) { m.currentTime = Math.min(\(max(position, 0)), m.duration); } })()"
        }
    }

    static func scan(_ browser: MediaPlayer) -> String {
        let hostTest = mediaHosts.map { "u contains \"\($0)\"" }.joined(separator: " or ")
        return """
            tell application id "\(browser.bundleIdentifier)"
                set js to \(AppleScriptRunner.quoted(readMedia))
                set found to ""
                repeat with w in windows
                    repeat with t in tabs of w
                        set u to URL of t
                        if u is not missing value and (\(hostTest)) then
                            \(runJavaScript(in: browser))
                            if r is not missing value and r is not "" then
                                if r starts with "{\\"playing\\":true" then return r
                                if found is "" then set found to r
                            end if
                        end if
                    end repeat
                end repeat
                return found
            end tell
            """
    }

    static func command(_ command: MediaCommand, inTabAt url: String, of browser: MediaPlayer) -> String {
        """
        tell application id "\(browser.bundleIdentifier)"
            set js to \(AppleScriptRunner.quoted(pageAction(for: command)))
            repeat with w in windows
                repeat with t in tabs of w
                    if URL of t is \(AppleScriptRunner.quoted(url)) then
                        \(runJavaScript(in: browser))
                        return
                    end if
                end repeat
            end repeat
        end tell
        """
    }

    /// Safari and the Chromium browsers name the same command differently.
    private static func runJavaScript(in browser: MediaPlayer) -> String {
        browser == .safari ? "set r to do JavaScript js in t" : "tell t to set r to (execute javascript js)"
    }
}
