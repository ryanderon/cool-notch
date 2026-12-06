import SwiftUI

/// When a once-per-second display should redraw. Ticks land on whole seconds after `anchor` (the moment
/// the counted value was last exact), so a tick that fires late never makes the display skip a second.
struct TickSchedule: Equatable {
    static let interval: TimeInterval = 1
    /// 10% of the interval, so the system can coalesce the wake-up with other work.
    static let tolerance: TimeInterval = 0.1

    let anchor: Date
    /// Nothing changes after this moment (the track or the countdown is over), so ticking stops.
    let end: Date

    /// Nil once `end` has passed.
    func delayUntilNextTick(after date: Date) -> TimeInterval? {
        guard date < end else { return nil }
        let sinceAnchor = date.timeIntervalSince(anchor)
        let nextTick = ((sinceAnchor / Self.interval).rounded(.down) + 1) * Self.interval
        return min(nextTick - sinceAnchor, end.timeIntervalSince(date))
    }
}

/// Hands its content the current date and refreshes it about once per second while a schedule is set.
/// With no schedule (paused, idle, notch hidden) the content is drawn once and nothing runs.
struct TickingClock<Content: View>: View {
    let schedule: TickSchedule?
    @ViewBuilder let content: (Date) -> Content
    @State private var now = Date()

    var body: some View {
        content(now)
            .task(id: schedule) { await tick() }
    }

    /// Stop points: SwiftUI cancels this task when the view leaves the screen or the schedule changes,
    /// and the loop ends by itself at the schedule's end.
    private func tick() async {
        now = Date()
        guard let schedule else { return }
        while let delay = schedule.delayUntilNextTick(after: now) {
            do {
                try await Task.sleep(for: .seconds(delay), tolerance: .seconds(TickSchedule.tolerance))
            } catch {
                return // Cancelled: the view is gone or a newer schedule took over.
            }
            now = Date()
        }
    }
}

/// Times as the widgets print them: `m:ss`, or `h:mm:ss` from one hour up. Fixed format rather than a
/// locale-aware one so the monospaced counters keep the same width in every region.
enum ClockText {
    static func minutesSeconds(_ interval: TimeInterval) -> String {
        let total = interval.isFinite ? Int(max(interval, 0)) : 0
        let seconds = total % 60
        let minutes = (total / 60) % 60
        let hours = total / 3600
        let paddedSeconds = seconds < 10 ? "0\(seconds)" : "\(seconds)"
        guard hours > 0 else { return "\(minutes):\(paddedSeconds)" }
        let paddedMinutes = minutes < 10 ? "0\(minutes)" : "\(minutes)"
        return "\(hours):\(paddedMinutes):\(paddedSeconds)"
    }
}
