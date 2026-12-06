import SwiftUI

/// Previous, play or pause, next. The buttons squash and spring on press (see `ControlFace`), and the
/// middle glyph morphs between play and pause.
struct TransportControls: View {
    enum Scale: Equatable {
        /// Three bare glyphs under the track labels in the nook widget.
        case compact
        /// A tighter row for the narrowest widget width.
        case tight
        /// The Music tab: larger glyphs, with play/pause on a soft round highlight.
        case roomy

        var skipSize: CGFloat {
            switch self {
            case .compact: 24
            case .tight: 22
            case .roomy: 36
            }
        }

        var playSize: CGFloat {
            switch self {
            case .compact: 28
            case .tight: 26
            case .roomy: 42
            }
        }

        var spacing: CGFloat { self == .roomy ? 30 : 2 }

        var width: CGFloat { 2 * skipSize + playSize + 2 * spacing }
    }

    @Environment(AppModel.self) private var model
    let isPlaying: Bool
    let scale: Scale

    var body: some View {
        HStack(spacing: scale.spacing) {
            Button { model.perform(.previousTrack) } label: { Image(systemName: "backward.fill") }
                .buttonStyle(NotchGhostButtonStyle(size: scale.skipSize))
                .help("Previous")
                .accessibilityLabel("Previous Track")
            PlayPauseButton(isPlaying: isPlaying, scale: scale)
            Button { model.perform(.nextTrack) } label: { Image(systemName: "forward.fill") }
                .buttonStyle(NotchGhostButtonStyle(size: scale.skipSize))
                .help("Next")
                .accessibilityLabel("Next Track")
        }
    }
}

private struct PlayPauseButton: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let isPlaying: Bool
    let scale: TransportControls.Scale

    var body: some View {
        let button = Button { model.perform(.playPause) } label: {
            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                .contentTransition(reduceMotion ? .opacity : .symbolEffect(.replace))
        }
        .animation(reduceMotion ? .smooth(duration: 0.2) : .notchPress, value: isPlaying)
        .help(isPlaying ? "Pause" : "Play")
        .accessibilityLabel(isPlaying ? "Pause" : "Play")
        if scale == .roomy {
            button.buttonStyle(NotchIconButtonStyle(size: scale.playSize))
        } else {
            button.buttonStyle(NotchGhostButtonStyle(size: scale.playSize))
        }
    }
}
