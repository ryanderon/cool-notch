import SwiftUI

/// The Music tab: the player on its own. Cover and labels on top with the equalizer at the trailing edge,
/// then the scrubber and a centered transport row.
struct MusicTabView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let track = model.media.nowPlaying {
            VStack(spacing: 6) {
                MusicTabHeader(track: track)
                PlaybackScrubber(track: track, timePlacement: .beside)
                TransportControls(isPlaying: track.isPlaying, scale: .roomy)
            }
            .padding(.horizontal, 8)
        } else {
            MediaEmptyState()
        }
    }
}

private struct MusicTabHeader: View {
    private static let artworkSize: CGFloat = 68
    /// One and a half times the size the effects are designed at.
    private static let equalizerSize = CGSize(width: 27, height: 24)

    let track: NowPlaying

    var body: some View {
        HStack(spacing: 14) {
            PlayerArtwork(player: track.source, size: Self.artworkSize)
            TrackLabels(track: track, scale: .roomy)
            NowPlayingEqualizer()
                .frame(width: Self.equalizerSize.width, height: Self.equalizerSize.height)
        }
        .frame(height: Self.artworkSize)
    }
}
