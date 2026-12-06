import SwiftUI

/// One countdown: Focus or Break, a ruler to choose the minutes, and the time in large digits.
/// The display tick runs once per second, only while a countdown is running and the notch is visible.
struct TimerWidget: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let countdown = model.countdown
        // The clock's last tick can be minutes old when a countdown starts or resumes. This body runs
        // again on every such change, so the panel is shown the later of the two moments and never
        // prints a stale time for a frame.
        let stateChange = Date()
        GeometryReader { proxy in
            TickingClock(schedule: schedule(for: countdown.state)) { tick in
                TimerPanel(
                    countdown: countdown, layout: TimerLayout(width: proxy.size.width), now: max(tick, stateChange)
                )
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func schedule(for state: CountdownTimer.State) -> TickSchedule? {
        guard case .running(let endDate) = state, model.isNotchVisibleToUser else { return nil }
        return TickSchedule(anchor: endDate, end: endDate)
    }
}

/// From six cells up the controls and the readout share one row, like a tape deck's transport; narrower
/// than that the readout gets its own row.
enum TimerLayout: Equatable {
    case wide
    case stacked

    /// "Start Timer", the sound toggle, and five large digits side by side.
    static let narrowestWideWidth: CGFloat = 200

    init(width: CGFloat) {
        self = width >= Self.narrowestWideWidth ? .wide : .stacked
    }
}

private struct TimerPanel: View {
    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let countdown: CountdownTimer
    let layout: TimerLayout
    let now: Date

    var body: some View {
        VStack(spacing: layout == .wide ? 9 : 4) {
            TimerModePicker(preferences: countdown.preferences, layout: layout)
                // The mode names the countdown that is running, so it cannot change under it.
                .disabled(countdown.state != .idle)
            TimerDialControl(
                minutes: Bindable(countdown.preferences).minutes, remainingMinutes: remainingMinutes, tint: tint
            )
            switch layout {
            case .wide:
                HStack(spacing: LofiMetric.gap) {
                    TimerButtons(countdown: countdown, layout: layout)
                    TimerSoundToggle(preferences: countdown.preferences)
                    Spacer(minLength: 0)
                    readout.frame(width: 68, alignment: .trailing)
                }
            case .stacked:
                HStack(spacing: LofiMetric.gap) {
                    readout
                    Spacer(minLength: 0)
                    TimerSoundToggle(preferences: countdown.preferences)
                }
                TimerButtons(countdown: countdown, layout: layout)
            }
        }
        // Start, pause, resume, cancel, and the end of a countdown each move the panel once.
        .animation(reduceMotion ? .smooth(duration: 0.2) : .notchTab, value: countdown.state)
    }

    private var readout: some View {
        TimerReadout(seconds: shownSeconds, tint: tint, size: layout == .wide ? 24 : 22)
    }

    /// Paused reads as parked: the accent leaves the digits and the ruler.
    private var tint: Color {
        if case .paused = countdown.state { theme.muted } else { theme.accent }
    }

    private var remainingMinutes: Double? {
        countdown.state == .idle ? nil : countdown.remaining(at: now) / 60
    }

    private var shownSeconds: TimeInterval {
        countdown.state == .idle
            ? TimeInterval(countdown.preferences.minutes * 60)
            : countdown.remaining(at: now).rounded(.up)
    }
}

/// Two segments with an accent film that slides to the chosen one.
private struct TimerModePicker: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let preferences: TimerPreferences
    let layout: TimerLayout
    @Namespace private var selection

    var body: some View {
        HStack(spacing: LofiMetric.gap) {
            ForEach(TimerMode.allCases) { mode in
                let isSelected = preferences.mode == mode
                Button { select(mode) } label: {
                    Text(mode.title).frame(maxWidth: layout == .stacked ? .infinity : nil)
                }
                .buttonStyle(NotchButtonStyle(isProminent: isSelected))
                .background {
                    if isSelected {
                        SelectionWash().matchedGeometryEffect(id: "mode", in: selection)
                    }
                }
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }

    /// The film slides, the ruler rolls to the mode's own length, and the digits follow, in one spring.
    private func select(_ mode: TimerMode) {
        withAnimation(reduceMotion ? .smooth(duration: 0.2) : .notchTab) {
            preferences.mode = mode
        }
    }
}

private struct TimerButtons: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let countdown: CountdownTimer
    let layout: TimerLayout

    var body: some View {
        HStack(spacing: LofiMetric.gap) {
            switch countdown.state {
            case .idle:
                Button(action: start) { title("Start Timer") }
                    .buttonStyle(NotchButtonStyle(isProminent: true))
                    .transition(swap)
            case .running:
                Button(action: countdown.pause) { title("Pause") }
                    .buttonStyle(NotchButtonStyle(isProminent: true))
                    .transition(swap)
                cancelButton.transition(swap)
            case .paused:
                Button(action: countdown.resume) { title("Resume") }
                    .buttonStyle(NotchButtonStyle(isProminent: true))
                    .transition(swap)
                cancelButton.transition(swap)
            }
        }
    }

    /// In the wide row Cancel is a round glyph so the sound toggle and the digits keep their places.
    @ViewBuilder private var cancelButton: some View {
        switch layout {
        case .wide:
            Button(action: countdown.reset) { Image(systemName: "xmark") }
                .buttonStyle(NotchIconButtonStyle(size: TimerSoundToggle.size))
                .help("Cancel")
                .accessibilityLabel("Cancel")
        case .stacked:
            Button(action: countdown.reset) { title("Cancel") }
                .buttonStyle(NotchButtonStyle())
        }
    }

    private var swap: AnyTransition {
        reduceMotion ? .opacity : .scale(scale: 0.85).combined(with: .opacity)
    }

    private func title(_ text: String) -> some View {
        Text(text)
            .lineLimit(1)
            .frame(maxWidth: layout == .stacked ? .infinity : nil)
    }

    private func start() {
        countdown.start(minutes: countdown.preferences.minutes)
    }
}

private struct TimerSoundToggle: View {
    static let size: CGFloat = 28

    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let preferences: TimerPreferences

    var body: some View {
        let playsSound = preferences.playsSound
        Button { preferences.playsSound.toggle() } label: {
            Image(systemName: playsSound ? "speaker.wave.2.fill" : "speaker.slash.fill")
                .foregroundStyle(playsSound ? theme.accent : theme.muted)
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(NotchIconButtonStyle(size: Self.size))
        .animation(reduceMotion ? nil : .notchPress, value: playsSound)
        .help(playsSound ? "A sound plays when the timer ends" : "The timer ends silently")
        .accessibilityLabel("Sound when the timer ends")
        .accessibilityValue(playsSound ? "On" : "Off")
    }
}

/// The digits roll when the time changes: once per second while counting down, and as fast as the dial
/// moves while a length is being chosen.
private struct TimerReadout: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let seconds: TimeInterval
    let tint: Color
    let size: CGFloat

    var body: some View {
        let text = ClockText.minutesSeconds(seconds)
        Text(text)
            .font(LofiFont.counter(size))
            .foregroundStyle(tint)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .contentTransition(.numericText(value: seconds))
            .animation(reduceMotion ? nil : .notchTab, value: text)
            .accessibilityLabel("Time remaining")
            .accessibilityValue(text)
    }
}
