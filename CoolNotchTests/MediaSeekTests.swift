import CoreGraphics
import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct MediaSeekTests {
    private let date = Date(timeIntervalSince1970: 3_000_000)

    private func track(duration: TimeInterval, position: TimeInterval = 40, from player: MediaPlayer = .spotify) -> NowPlaying {
        var track = NowPlaying(trackID: "id", title: "Song", artist: "Artist", album: "Album", duration: duration,
                               isPlaying: true, position: position, positionDate: date)
        track.source = player
        track.artworkURL = URL(string: "https://example.com/cover.jpg")
        return track
    }

    @Test func everySourceCanSeekInsideATrackOfKnownLength() {
        for player in MediaPlayer.allCases {
            #expect(track(duration: 200, from: player).canSeek)
        }
    }

    @Test func aLiveStreamCannotSeek() {
        #expect(!track(duration: 0).canSeek)
        #expect(!track(duration: .infinity).canSeek)
        #expect(track(duration: 0).seekPosition(atFraction: 0.5) == 0)
    }

    @Test func aDragMapsToSecondsAndStaysInsideTheTrack() {
        let song = track(duration: 200)

        #expect(song.seekPosition(atFraction: 0.25) == 50)
        #expect(song.seekPosition(atFraction: -1) == 0)
        #expect(song.seekPosition(atFraction: 3) == 200)
    }

    @Test func seekingMovesThePlayheadAndKeepsEverythingElse() {
        let later = date.addingTimeInterval(5)

        let moved = track(duration: 200, from: .appleMusic).seeking(to: 120, at: later)

        #expect(moved.position == 120)
        #expect(moved.positionDate == later)
        #expect(moved.elapsed(at: later.addingTimeInterval(2)) == 122)
        #expect(moved.source == .appleMusic)
        #expect(moved.artworkURL == URL(string: "https://example.com/cover.jpg"))
        #expect(moved.trackID == "id" && moved.title == "Song" && moved.isPlaying)
    }

    @Test func seekingPastEitherEndIsClamped() {
        #expect(track(duration: 200).seeking(to: 999, at: date).position == 200)
        #expect(track(duration: 200).seeking(to: -4, at: date).position == 0)
        #expect(track(duration: 0, position: 12).seeking(to: 60, at: date).position == 12)
    }

    @Test func playersShareTheSameTransportVerbs() {
        #expect(PlayerScript.source(for: .playPause, applicationName: "Spotify") == "tell application \"Spotify\" to playpause")
        #expect(PlayerScript.source(for: .nextTrack, applicationName: "Music") == "tell application \"Music\" to next track")
        #expect(PlayerScript.source(for: .previousTrack, applicationName: "Music").hasSuffix("to previous track"))
    }

    @Test func seekScriptSetsThePlayerPositionInSecondsWithAPeriod() {
        #expect(PlayerScript.source(for: .seek(to: 71.26), applicationName: "Spotify")
            == "tell application \"Spotify\" to set player position to 71.3")
        #expect(PlayerScript.source(for: .seek(to: 0), applicationName: "Music").hasSuffix("set player position to 0.0"))
        #expect(PlayerScript.source(for: .seek(to: -3), applicationName: "Music").hasSuffix("set player position to 0.0"))
    }

    @Test func browserSeekSetsCurrentTimeInsideTheMediaElement() {
        let action = BrowserMediaScript.pageAction(for: .seek(to: 42.5))

        #expect(action.contains("m.currentTime = Math.min(42.5, m.duration)"))
        #expect(action.contains("isFinite(m.duration)"))
    }

    @Test func heldKnobShowsTheDraggedTimeWithoutTouchingTheTrack() {
        let playing = PlaybackReading(track: track(duration: 200), at: date)

        let held = playing.scrubbed(toFraction: 0.5)

        #expect(held.elapsed == 100)
        #expect(held.elapsedText == "1:40")
        #expect(held.durationText == playing.durationText)
        #expect(playing.scrubbed(toFraction: 7).fraction == 1)
        #expect(PlaybackReading(track: track(duration: 0), at: date).scrubbed(toFraction: 0.5).elapsed == 40)
    }

    @Test func knobStaysInsideTheBarAndPointerMapsBack() {
        let geometry = ScrubberGeometry(width: 212, knobSize: 12)

        #expect(geometry.knobCenter(atFraction: 0) == 6)
        #expect(geometry.knobCenter(atFraction: 1) == 206)
        #expect(geometry.knobCenter(atFraction: 0.5) == 106)
        #expect(geometry.fraction(atPointerX: 106) == 0.5)
        #expect(geometry.fraction(atPointerX: -20) == 0)
        #expect(geometry.fraction(atPointerX: 900) == 1)
        #expect(ScrubberGeometry(width: 0, knobSize: 12).fraction(atPointerX: 5) == 0)
    }

    @Test func missingTitleAndArtistGetReadablePlaceholders() {
        var nameless = NowPlaying(trackID: "id", title: "", artist: "", album: "", duration: 10,
                                  isPlaying: true, position: 0, positionDate: date)

        #expect(nameless.displayTitle == "Unknown Title")
        #expect(nameless.displayArtist == "Unknown Artist")

        nameless.source = .safari
        #expect(nameless.displayArtist == "Safari")
        #expect(track(duration: 10).displayTitle == "Song")
        #expect(track(duration: 10).displayArtist == "Artist")
    }

    @Test func emptyStateNamesTheCauseAndTheFix() {
        let closed = MediaAbsence(enabledPlayers: [.spotify, .appleMusic]) { _ in false }
        let idle = MediaAbsence(enabledPlayers: [.appleMusic, .browsers]) { $0 == .appleMusic }

        #expect(closed == .playerNotRunning(.spotify))
        #expect(closed.message == "No app seems to be running")
        #expect(closed.actionTitle == "Open Spotify")
        #expect(idle == .nothingPlaying(.appleMusic))
        #expect(idle.message == "Nothing playing")
        #expect(idle.actionTitle == "Open Apple Music")
    }

    @Test func emptyStateWithoutAPlayerPointsAtSettings() {
        let off = MediaAbsence(enabledPlayers: []) { _ in true }
        let browsersOnly = MediaAbsence(enabledPlayers: [.browsers]) { _ in true }

        #expect(off == .noPlayerEnabled)
        #expect(off.message == "No media player turned on")
        #expect(off.actionTitle == "Choose Players")
        #expect(browsersOnly == .nothingPlayingInBrowsers)
        #expect(browsersOnly.actionTitle == nil)
    }
}
