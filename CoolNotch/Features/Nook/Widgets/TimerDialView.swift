import SwiftUI

/// The ruler drawing. `position` (minutes under the marker) is animatable, so letting go of the dial,
/// switching between Focus and Break, and a countdown ending all settle with a spring instead of a jump.
struct TimerRuler: View, Animatable {
    static let height: CGFloat = 36
    private static let labelInterval = 5
    private static let midline: CGFloat = 20

    @Environment(\.lofi) private var theme
    let dial: TimerDial
    var position: Double
    let tint: Color

    var animatableData: Double {
        get { position }
        set { position = newValue }
    }

    var body: some View {
        let ink = RulerInk(reached: tint, ahead: theme.line, marker: theme.text, label: theme.muted)
        Canvas { context, size in
            drawTicks(in: &context, size: size, ink: ink)
            drawMarker(in: &context, size: size, ink: ink)
        }
        .frame(height: Self.height)
        .mask(edgeFade)
    }

    /// Ticks run out softly at both ends instead of being cut by the widget's edge. Only the mask's alpha
    /// matters, so any opaque theme color will do.
    private var edgeFade: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: theme.ink.opacity(0), location: 0),
                .init(color: theme.ink, location: 0.2),
                .init(color: theme.ink, location: 0.8),
                .init(color: theme.ink.opacity(0), location: 1)
            ],
            startPoint: .leading, endPoint: .trailing
        )
    }

    private func drawTicks(in context: inout GraphicsContext, size: CGSize, ink: RulerInk) {
        let chosen = dial.snappedMinutes(at: position)
        for minute in dial.visibleMinutes(at: position, width: size.width) {
            let x = size.width / 2 + dial.offset(ofMinute: minute, at: position)
            let isLabeled = minute.isMultiple(of: Self.labelInterval)
            let length: CGFloat = isLabeled ? 14 : 10
            let tick = CGRect(x: x - 0.75, y: Self.midline - length / 2, width: 1.5, height: length)
            // Half a tick of slack so the tick under the marker counts as reached while the ruler settles.
            let isReached = Double(minute) <= position + 0.5
            context.fill(Path(roundedRect: tick, cornerRadius: 0.75), with: .color(isReached ? ink.reached : ink.ahead))
            if isLabeled {
                let label = Text("\(minute)")
                    .font(LofiFont.counter(9))
                    .foregroundStyle(minute == chosen ? ink.marker : ink.label)
                context.draw(label, at: CGPoint(x: x, y: 5))
            }
        }
    }

    private func drawMarker(in context: inout GraphicsContext, size: CGSize, ink: RulerInk) {
        let center = size.width / 2
        let needle = CGRect(x: center - 1, y: Self.midline - 9, width: 2, height: 18)
        context.fill(Path(roundedRect: needle, cornerRadius: 1), with: .color(ink.marker))
        var pointer = Path()
        pointer.move(to: CGPoint(x: center, y: Self.midline + 11))
        pointer.addLine(to: CGPoint(x: center + 4, y: Self.midline + 16))
        pointer.addLine(to: CGPoint(x: center - 4, y: Self.midline + 16))
        pointer.closeSubpath()
        context.fill(pointer, with: .color(ink.reached))
    }
}

private struct RulerInk {
    let reached: Color
    let ahead: Color
    let marker: Color
    let label: Color
}

/// The dial as a control: drag it, flick it, or scroll over it, and it settles on a whole minute.
/// While a countdown runs it is handed the time left instead and becomes a draining gauge.
struct TimerDialControl: View {
    static let dial = TimerDial(range: TimerPreferences.minuteRange, tickSpacing: 7)

    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var minutes: Int
    /// Minutes left on a running or paused countdown; nil while the dial is there to be set.
    let remainingMinutes: Double?
    let tint: Color

    /// Where the ruler is while a drag or a swipe holds it between two minutes.
    @State private var heldPosition: Double?
    @State private var dragOrigin: Double?
    @State private var swipeOrigin: Double?
    @State private var swipeTravel: CGFloat = 0
    @State private var scrollWatch = ScrollWheelWatch()

    var body: some View {
        TimerRuler(dial: Self.dial, position: remainingMinutes ?? heldPosition ?? Double(minutes), tint: tint)
            .contentShape(Rectangle())
            .gesture(drag)
            .onHover(perform: hoverChanged)
            .allowsHitTesting(remainingMinutes == nil)
            // Stop points for the scroll watch: the pointer leaving, a countdown taking over the dial,
            // and the widget going away.
            .onChange(of: remainingMinutes == nil) { _, isSettable in
                if !isSettable {
                    scrollWatch.stop()
                }
            }
            .onDisappear(perform: scrollWatch.stop)
            .accessibilityElement()
            .accessibilityLabel("Timer length")
            .accessibilityValue(minutes == 1 ? "1 minute" : "\(minutes) minutes")
            .accessibilityAdjustableAction(adjust)
            .help("Drag or scroll to set the minutes")
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { value in
                let origin = dragOrigin ?? heldPosition ?? Double(minutes)
                dragOrigin = origin
                hold(at: Self.dial.position(from: origin, pulledBy: value.translation.width))
            }
            .onEnded { value in
                let origin = dragOrigin ?? Double(minutes)
                dragOrigin = nil
                // A flick carries the ruler on to where the gesture was heading.
                settle(at: Self.dial.position(from: origin, pulledBy: value.predictedEndTranslation.width))
            }
    }

    /// The scroll watch lives only while the pointer is on the dial.
    private func hoverChanged(_ isHovering: Bool) {
        if isHovering {
            scrollWatch.start(onScroll: scrolled)
        } else {
            scrollWatch.stop()
            endSwipe()
        }
    }

    private func scrolled(_ event: NSEvent) {
        switch DialScroll(event) {
        case .pull(let distance):
            let origin = swipeOrigin ?? heldPosition ?? Double(minutes)
            swipeOrigin = origin
            swipeTravel += distance
            hold(at: Self.dial.position(from: origin, pulledBy: swipeTravel))
        case .settle:
            endSwipe()
        case .step(let change):
            settle(at: Double(minutes + change))
        case .ignore:
            break
        }
    }

    private func endSwipe() {
        guard swipeOrigin != nil else { return }
        swipeOrigin = nil
        swipeTravel = 0
        settle(at: heldPosition ?? Double(minutes))
    }

    private func adjust(_ direction: AccessibilityAdjustmentDirection) {
        switch direction {
        case .increment: settle(at: Double(minutes + 1))
        case .decrement: settle(at: Double(minutes - 1))
        @unknown default: break
        }
    }

    private func hold(at position: Double) {
        heldPosition = position
        minutes = Self.dial.snappedMinutes(at: position)
    }

    /// One spring onto the nearest whole minute; nothing moves after it lands.
    private func settle(at position: Double) {
        withAnimation(reduceMotion ? .smooth(duration: 0.2) : .notchTab) {
            minutes = Self.dial.snappedMinutes(at: position)
            heldPosition = nil
        }
    }
}
