import SwiftUI

/// The cover of whatever is playing, as a continuous squircle. A new cover fades in over the old one with
/// a small spring; the transition ends by itself.
struct MediaArtworkThumbnail: View {
    @Environment(AppModel.self) private var model
    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let size: CGFloat

    var body: some View {
        let artwork = model.media.artwork
        let coverID = artwork.map { ObjectIdentifier($0.image) }
        ZStack {
            cover(artwork)
                .id(coverID)
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.9)))
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .animation(reduceMotion ? .smooth(duration: 0.2) : .notchTab, value: coverID)
        .accessibilityHidden(true)
    }

    private var cornerRadius: CGFloat {
        ArtworkCorner.radius(forSize: size, setting: model.settings.liveActivities.albumCornerRadius)
    }

    @ViewBuilder
    private func cover(_ artwork: ProcessedArtwork?) -> some View {
        if let artwork {
            Image(decorative: artwork.image, scale: 2)
                .resizable()
                .interpolation(.medium)
        } else {
            Image(systemName: "music.note")
                .font(.system(size: size * 0.42, weight: .medium))
                .foregroundStyle(theme.muted)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(theme.raised)
        }
    }
}

/// Turns the "album corner radius" setting into points for artwork of any size.
enum ArtworkCorner {
    /// The setting is defined on the 24 pt thumbnail in the live activity wing.
    private static let referenceSize: CGFloat = 24

    /// The corner grows with the cover, so the big artwork in the nook is the same squircle as the
    /// thumbnail beside the notch. At the default setting a 67 pt cover lands on `LofiMetric.artworkRadius`.
    static func radius(forSize size: CGFloat, setting: Int) -> CGFloat {
        CGFloat(max(setting, 0)) * size / referenceSize
    }
}

extension MediaService {
    /// Colors for the visualizer: from the artwork when the user wants that and a cover is loaded,
    /// otherwise from the palette the notch is themed with.
    func visualizerColors(for settings: LiveActivitySettings, palette: LofiPalette) -> [CGColor] {
        guard settings.coloredEffects, let artwork else {
            return VisualizerPalette.colors(for: palette, effect: settings.mediaEffect)
        }
        return VisualizerPalette.colors(around: artwork.dominantColor)
    }
}
