import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct MediaSourcesTests {
    private let date = Date(timeIntervalSince1970: 2_000_000)

    private func track(_ id: String, from player: MediaPlayer, isPlaying: Bool) -> NowPlaying {
        var track = NowPlaying(trackID: id, title: id, artist: "", album: "", duration: 100,
                               isPlaying: isPlaying, position: 0, positionDate: date)
        track.source = player
        return track
    }

    @Test func appleMusicScriptResultBecomesNowPlaying() {
        let fields: [String?] = ["playing", "ABC123", "Song", "Artist", "Album", "215,5", "12.25"]
        guard case .playing(let track) = AppleMusicPlaybackParser.update(fields: fields, receivedAt: date) else {
            Issue.record("Expected playing")
            return
        }
        #expect(track.source == .appleMusic)
        #expect(track.duration == 215.5)
        #expect(track.position == 12.25)
    }

    @Test func stoppedAppleMusicReturnsOnlyItsState() {
        #expect(AppleMusicPlaybackParser.update(fields: ["stopped"], receivedAt: date) == .stopped)
    }

    @Test func browserPageJSONBecomesNowPlaying() {
        let json = """
            {"playing":false,"title":"Video","artist":"Channel","album":"","artwork":"https://i.ytimg.com/a.jpg",\
            "duration":300,"position":42,"url":"https://www.youtube.com/watch?v=1"}
            """
        guard case .paused(let track) = BrowserMediaParser.update(json: json, from: .chrome, receivedAt: date) else {
            Issue.record("Expected paused")
            return
        }
        #expect(track.source == .chrome)
        #expect(track.trackID == "https://www.youtube.com/watch?v=1")
        #expect(track.artworkURL == URL(string: "https://i.ytimg.com/a.jpg"))
    }

    @Test func emptyOrBrokenBrowserResultMeansStopped() {
        #expect(BrowserMediaParser.update(json: "", from: .safari, receivedAt: date) == .stopped)
        #expect(BrowserMediaParser.update(json: "{nope", from: .safari, receivedAt: date) == .stopped)
    }

    @Test func playingPlayerWinsOverAPausedOne() {
        var arbiter = NowPlayingArbiter()
        arbiter.receive(.paused(track("a", from: .spotify, isPlaying: false)), from: .spotify)
        arbiter.receive(.playing(track("b", from: .chrome, isPlaying: true)), from: .chrome)
        #expect(arbiter.nowPlaying?.trackID == "b")
        arbiter.receive(.paused(track("a", from: .spotify, isPlaying: false)), from: .spotify)
        #expect(arbiter.nowPlaying?.trackID == "b")
    }

    @Test func stoppingTheCurrentPlayerFallsBackToAnother() {
        var arbiter = NowPlayingArbiter()
        arbiter.receive(.playing(track("a", from: .spotify, isPlaying: true)), from: .spotify)
        arbiter.receive(.playing(track("b", from: .appleMusic, isPlaying: true)), from: .appleMusic)
        arbiter.receive(.stopped, from: .appleMusic)
        #expect(arbiter.nowPlaying?.trackID == "a")
        arbiter.receive(.stopped, from: .spotify)
        #expect(arbiter.nowPlaying == nil)
    }

    @Test func repeatedPolledReportsAreNotNoticeable() {
        let first = track("a", from: .chrome, isPlaying: true)
        var later = first
        later = NowPlaying(trackID: "a", title: "a", artist: "", album: "", duration: 100, isPlaying: true,
                           position: 2, positionDate: date.addingTimeInterval(2))
        later.source = .chrome
        #expect(!later.differsNoticeably(from: first))
        var seeked = later
        seeked = NowPlaying(trackID: "a", title: "a", artist: "", album: "", duration: 100, isPlaying: true,
                            position: 60, positionDate: date.addingTimeInterval(2))
        seeked.source = .chrome
        #expect(seeked.differsNoticeably(from: first))
    }

    @Test func browserScanOnlyAsksMediaSites() {
        let script = BrowserMediaScript.scan(.safari)
        #expect(script.contains("do JavaScript js in t"))
        #expect(script.contains("u contains \"youtube.com\""))
        #expect(BrowserMediaScript.scan(.chrome).contains("execute javascript js"))
    }
}
