import SwiftUI

/// Title, album, and artist of the current track. A new track slides in from below while the old one
/// leaves upward; the spring settles and nothing moves until the next track.
struct TrackLabels: View {
    enum Scale {
        /// Beside the artwork in the nook widget.
        case compact
        /// The Music tab, which has the panel to itself.
        case roomy

        var titleSize: CGFloat { self == .roomy ? 17 : 15 }
        var detailSize: CGFloat { self == .roomy ? 13 : 12 }
    }

    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let track: NowPlaying
    let scale: Scale

    var body: some View {
        ZStack(alignment: .leading) {
            lines
                .id(track.trackID)
                .transition(reduceMotion ? .opacity : .trackChange)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .clipped()
        .animation(reduceMotion ? .smooth(duration: 0.2) : .notchTab, value: track.trackID)
        .help(([track.displayTitle] + details).joined(separator: "\n"))
        .accessibilityElement(children: .combine)
    }

    private var lines: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(track.displayTitle)
                .font(LofiFont.label(scale.titleSize, weight: .semibold))
                .foregroundStyle(theme.text)
                .lineLimit(scale == .compact ? 2 : 1)
                .fixedSize(horizontal: false, vertical: true)
            // Keyed by position: a self-titled album has the same text on both lines.
            ForEach(Array(details.enumerated()), id: \.offset) { _, detail in
                Text(detail)
                    .font(LofiFont.label(scale.detailSize, weight: .regular))
                    .foregroundStyle(theme.muted)
                    .lineLimit(1)
            }
        }
    }

    /// Album, then artist. A single or a browser tab often repeats the title as its album; saying it
    /// twice would only push the artist down.
    private var details: [String] {
        let album = track.album.isEmpty || track.album == track.title ? nil : track.album
        return [album, track.displayArtist].compactMap { $0 }
    }
}

private extension AnyTransition {
    static var trackChange: AnyTransition {
        .asymmetric(
            insertion: .opacity.combined(with: .offset(y: 10)),
            removal: .opacity.combined(with: .offset(y: -10))
        )
    }
}
