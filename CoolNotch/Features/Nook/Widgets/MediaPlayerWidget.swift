import SwiftUI

/// The focal point of the nook: artwork, what is playing, transport, and how far along it is.
struct MediaPlayerWidget: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let track = model.media.nowPlaying {
            VStack(spacing: 8) {
                // The roomy header needs five cells; at the four-cell minimum the tight one takes over.
                ViewThatFits(in: .horizontal) {
                    NowPlayingHeader(track: track, artworkSize: 76, transport: .compact)
                    NowPlayingHeader(track: track, artworkSize: 60, transport: .tight)
                }
                PlaybackScrubber(track: track, timePlacement: .below)
            }
        } else {
            MediaEmptyState()
        }
    }
}

private struct NowPlayingHeader: View {
    /// The transport glyphs sit inside invisible hover circles; pulling the row left by the circle's
    /// margin lines the first glyph up with the text above it.
    private static let transportOutdent: CGFloat = 3

    let track: NowPlaying
    let artworkSize: CGFloat
    let transport: TransportControls.Scale

    var body: some View {
        HStack(spacing: 10) {
            PlayerArtwork(player: track.source, size: artworkSize)
            VStack(alignment: .leading, spacing: 4) {
                TrackLabels(track: track, scale: .compact)
                TransportControls(isPlaying: track.isPlaying, scale: transport)
                    .padding(.leading, -Self.transportOutdent)
            }
            // The ideal width is pinned to the transport row: a long title must truncate, not make the
            // header look too wide to fit.
            .frame(minWidth: labelWidth, idealWidth: labelWidth, maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: artworkSize)
    }

    private var labelWidth: CGFloat {
        transport.width - Self.transportOutdent
    }
}
