import SwiftUI

/// The Mac's vital signs as stat cards: CPU with its recent history, the battery, and, when there is
/// room, memory. Whatever has no card is a quiet line under them.
/// The widget drives the monitor's only timer: it samples while this view is on screen and the notch is
/// visible to the user, and stops the moment either ends.
struct PulseWidget: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let monitor = model.pulse
        let shownRows = model.settings.pulse.shownRows
        Group {
            if monitor.hasReadFailed {
                WidgetMessage(
                    systemImage: "waveform.path.ecg",
                    message: "macOS refused the system counters. Reopen the nook to try again."
                )
            } else {
                ViewThatFits(in: .horizontal) {
                    PulseBoard(monitor: monitor, shownRows: shownRows, layout: .wide)
                        .frame(minWidth: PulseLayout.narrowestWideWidth)
                    PulseBoard(monitor: monitor, shownRows: shownRows, layout: .compact)
                }
            }
        }
        .onAppear { applySampling(activePlan) }
        .onChange(of: activePlan) { _, plan in applySampling(plan) }
        .onDisappear { monitor.stopSampling() }
    }

    /// Nil while the panel is covered, the user is away, or the screen is locked: nobody can read the numbers.
    private var activePlan: PulseSamplingPlan? {
        model.isNotchVisibleToUser ? model.settings.pulse.samplingPlan : nil
    }

    private func applySampling(_ plan: PulseSamplingPlan?) {
        if let plan {
            model.pulse.startSampling(plan)
        } else {
            model.pulse.stopSampling()
        }
    }
}

enum PulseLayout {
    /// Two cards, with memory and network as two lines under them: the default four cells.
    case compact
    /// Memory gets a card of its own, and what is left fits on one line.
    case wide

    /// Three cards that can still print "100%" next to their glyph: six cells.
    static let narrowestWideWidth: CGFloat = 210
}

private struct PulseBoard: View {
    let monitor: SystemPulseMonitor
    let shownRows: Set<PulseRow>
    let layout: PulseLayout

    var body: some View {
        VStack(spacing: LofiMetric.gap) {
            HStack(spacing: LofiMetric.gap) {
                CPUCard(readings: monitor.readings)
                if shownRows.contains(.battery) {
                    BatteryCard(battery: monitor.battery)
                }
                if layout == .wide && shownRows.contains(.memory) {
                    MemoryCard(
                        usage: monitor.readings.memory,
                        needsAttention: monitor.memoryPressure.level.needsAttention
                    )
                }
            }
            captions
        }
    }

    @ViewBuilder private var captions: some View {
        let showsMemory = shownRows.contains(.memory)
        let showsNetwork = shownRows.contains(.network)
        if showsMemory || showsNetwork {
            switch layout {
            case .compact:
                VStack(alignment: .leading, spacing: 2) {
                    if showsMemory { memoryCaption }
                    if showsNetwork { NetworkCaption(rate: monitor.readings.network) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            case .wide:
                HStack(spacing: 0) {
                    if showsMemory { memoryCaption }
                    Spacer(minLength: LofiMetric.gap)
                    if showsNetwork { NetworkCaption(rate: monitor.readings.network) }
                }
                .padding(.horizontal, 2)
            }
        }
    }

    private var memoryCaption: some View {
        MemoryCaption(
            usage: monitor.readings.memory,
            needsAttention: monitor.memoryPressure.level.needsAttention
        )
    }
}

/// One quiet line under the cards: a glyph that names the reading, then its value.
private struct PulseCaption<Value: View>: View {
    @Environment(\.lofi) private var theme
    let systemImage: String
    @ViewBuilder let value: Value

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: systemImage)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(theme.muted)
                .frame(width: 12)
            value
                .font(LofiFont.counter(10))
                .lineLimit(1)
        }
        .fixedSize()
        .frame(height: 13)
        .accessibilityElement(children: .combine)
    }
}

private struct MemoryCaption: View {
    @Environment(\.lofi) private var theme
    let usage: MemoryUsage?
    let needsAttention: Bool

    var body: some View {
        PulseCaption(systemImage: "memorychip") {
            if let usage {
                PulseValue(text: PulseFormat.memory(usage), tint: needsAttention ? theme.signal : theme.text)
            } else {
                PulseValue(text: "Measuring...", tint: theme.muted)
            }
        }
        .accessibilityLabel("Memory")
    }
}

/// Down and up rates. They need two samples, so the line says "Measuring..." for the first second.
private struct NetworkCaption: View {
    @Environment(\.lofi) private var theme
    let rate: NetworkRate?

    var body: some View {
        PulseCaption(systemImage: "network") {
            if let rate {
                HStack(spacing: 6) {
                    direction("arrow.down", bytesPerSecond: rate.receivedBytesPerSecond, name: "Down")
                    direction("arrow.up", bytesPerSecond: rate.sentBytesPerSecond, name: "Up")
                }
            } else {
                PulseValue(text: "Measuring...", tint: theme.muted)
            }
        }
        .accessibilityLabel("Network")
    }

    private func direction(_ systemImage: String, bytesPerSecond: Double, name: String) -> some View {
        HStack(spacing: 1) {
            Image(systemName: systemImage)
                .font(.system(size: 7, weight: .bold))
                .foregroundStyle(theme.muted)
                .accessibilityLabel(name)
            PulseValue(text: PulseFormat.byteRate(bytesPerSecond), tint: theme.text)
        }
    }
}

/// A caption's number. It rolls to its new value once per sample.
private struct PulseValue: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let text: String
    let tint: Color

    var body: some View {
        Text(text)
            .foregroundStyle(tint)
            .contentTransition(.numericText())
            .animation(reduceMotion ? nil : .notchTab, value: text)
    }
}
