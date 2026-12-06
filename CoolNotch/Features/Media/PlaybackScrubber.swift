import SwiftUI

/// How far along the track is, with the elapsed and total time. When the source can seek, the bar has a
/// round knob: dragging it moves the bar and the times locally, and one seek is sent when the drag ends,
/// never a stream of commands on the way.
///
/// Stop points: the once-per-second redraw runs only while the track plays and the notch is visible
/// (`TickingClock`); the springs on the knob and the bar end by themselves.
struct PlaybackScrubber: View {
    enum TimePlacement {
        /// Under the bar, at its ends: the nook widget.
        case below
        /// On the bar's line, left and right of it: the Music tab.
        case beside
    }

    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let track: NowPlaying
    let timePlacement: TimePlacement
    /// Where the knob is held during a drag, as a fraction of the bar.
    @State private var heldFraction: Double?

    var body: some View {
        TickingClock(schedule: model.isNotchVisibleToUser ? track.scrubberSchedule : nil) { now in
            let playing = PlaybackReading(track: track, at: now)
            let reading = heldFraction.map(playing.scrubbed(toFraction:)) ?? playing
            arranged(reading)
                // A seek or a new track moves the bar with a spring; the per-second step is too small to need one.
                .animation(reduceMotion ? .smooth(duration: 0.2) : .notchTab, value: track.positionDate)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Playback Position")
                .accessibilityValue("\(reading.elapsedText) of \(reading.durationText)")
        }
    }

    @ViewBuilder
    private func arranged(_ reading: PlaybackReading) -> some View {
        let bar = ScrubberBar(fraction: reading.fraction, canSeek: track.canSeek, heldFraction: $heldFraction) {
            model.perform(.seek(to: track.seekPosition(atFraction: $0)))
        }
        switch timePlacement {
        case .below:
            VStack(spacing: 1) {
                bar
                HStack {
                    ScrubberTime(text: reading.elapsedText)
                    Spacer()
                    ScrubberTime(text: reading.durationText)
                }
            }
        case .beside:
            HStack(spacing: 10) {
                ScrubberTime(text: reading.elapsedText)
                bar
                ScrubberTime(text: reading.durationText)
            }
        }
    }
}

private struct ScrubberTime: View {
    @Environment(\.lofi) private var theme
    let text: String

    var body: some View {
        Text(text)
            .font(LofiFont.counter(10))
            .foregroundStyle(theme.muted)
            .contentTransition(.numericText())
            .animation(.notchTab, value: text)
    }
}

/// The played part is `theme.text`, not the accent: it is the brightest tone of every palette, so the bar
/// reads the same on all five, and the accent stays free for the one primary action of a widget.
private struct ScrubberBar: View {
    private static let trackHeight: CGFloat = 5
    private static let knobSize: CGFloat = 12
    /// The knob while the pointer is on the bar or dragging it.
    private static let activeKnobSize: CGFloat = 16

    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let fraction: Double
    let canSeek: Bool
    @Binding var heldFraction: Double?
    let seek: (Double) -> Void
    @State private var isHovered = false

    private var isActive: Bool { canSeek && (isHovered || heldFraction != nil) }

    var body: some View {
        GeometryReader { proxy in
            let geometry = ScrubberGeometry(width: proxy.size.width, knobSize: Self.knobSize)
            let knobSize = isActive ? Self.activeKnobSize : Self.knobSize
            ZStack(alignment: .leading) {
                Capsule().fill(theme.line)
                    .frame(height: Self.trackHeight)
                Capsule().fill(theme.text)
                    .frame(width: playedWidth(in: geometry), height: Self.trackHeight)
                if canSeek {
                    Circle().fill(theme.text)
                        .frame(width: knobSize, height: knobSize)
                        .position(x: geometry.knobCenter(atFraction: fraction), y: proxy.size.height / 2)
                }
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(canSeek ? drag(in: geometry) : nil)
        }
        .frame(height: Self.activeKnobSize)
        .onHover { isHovered = $0 }
        .animation(reduceMotion ? .smooth(duration: 0.15) : .notchHover, value: isActive)
    }

    /// With a knob the played part ends under its center; without one it is a plain share of the bar.
    private func playedWidth(in geometry: ScrubberGeometry) -> CGFloat {
        guard canSeek else {
            return fraction > 0 ? max(geometry.width * CGFloat(min(fraction, 1)), Self.trackHeight) : 0
        }
        return geometry.knobCenter(atFraction: fraction)
    }

    private func drag(in geometry: ScrubberGeometry) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { heldFraction = geometry.fraction(atPointerX: $0.location.x) }
            .onEnded { value in
                seek(geometry.fraction(atPointerX: value.location.x))
                heldFraction = nil
            }
    }
}
