import AppKit

/// Reads trackpad and mouse-wheel scrolling for the timer's dial. SwiftUI has no scroll-wheel gesture for
/// a view that is not a scroll view, so this watches the app's own scroll events (never other apps').
/// It exists only between `start` and `stop`: the dial starts it when the pointer enters and stops it
/// when the pointer leaves or the widget goes away.
final class ScrollWheelWatch {
    private var monitor: Any?

    /// Scroll events are consumed while watching, so a swipe on the dial does not also reach the notch's
    /// own gestures.
    func start(onScroll: @escaping (NSEvent) -> Void) {
        stop()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { event in
            onScroll(event)
            return nil
        }
    }

    func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
    }
}

/// What one scroll event asks of the dial.
enum DialScroll {
    /// A trackpad swipe in progress: the ruler follows the fingers by this many points.
    case pull(CGFloat)
    /// The fingers lifted: the ruler settles on a whole minute.
    case settle
    /// One notch of a mouse wheel: a whole minute up or down.
    case step(Int)
    /// Momentum after the fingers lifted, and trackpad swipes that are mostly vertical.
    case ignore

    init(_ event: NSEvent) {
        if !event.momentumPhase.isEmpty {
            self = .ignore
        } else if event.phase.contains(.ended) || event.phase.contains(.cancelled) {
            self = .settle
        } else if event.hasPreciseScrollingDeltas {
            let isHorizontal = abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY)
            self = isHorizontal ? .pull(event.scrollingDeltaX) : .ignore
        } else if event.scrollingDeltaY != 0 {
            self = .step(event.scrollingDeltaY > 0 ? 1 : -1)
        } else {
            self = .ignore
        }
    }
}
