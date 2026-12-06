import SwiftUI

/// A stat card: a glyph and a reading on the top line, a hairline, then a small graphic of the same
/// reading. The reading rolls when a sample changes it.
struct PulseCard<Graphic: View>: View {
    private static var inset: CGFloat { 8 }

    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let systemImage: String
    /// Nil until the first measurement: the card says so in its graphic instead of printing a number.
    let reading: String?
    let tint: Color
    @ViewBuilder let graphic: Graphic

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 2) {
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(theme.muted)
                Spacer(minLength: 0)
                if let reading {
                    Text(reading)
                        .font(LofiFont.counter(13, weight: .semibold))
                        .foregroundStyle(tint)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .contentTransition(.numericText())
                        .animation(reduceMotion ? nil : .notchTab, value: reading)
                }
            }
            .frame(height: 16)
            Rectangle().fill(theme.line).frame(height: 0.5)
            graphic.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(Self.inset)
        .background(theme.surface, in: cardShape)
        .overlay(cardShape.strokeBorder(theme.line.opacity(0.7), lineWidth: 0.5))
        .accessibilityElement(children: .ignore)
    }

    private var cardShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: LofiMetric.cardRadius, style: .continuous)
    }
}

/// The soft fill under a chart line or inside a level gauge: the reading's color, fading downwards.
enum PulseTint {
    static func fade(_ tint: Color, from top: Double, to bottom: Double) -> LinearGradient {
        LinearGradient(colors: [tint.opacity(top), tint.opacity(bottom)], startPoint: .top, endPoint: .bottom)
    }
}

/// Words in a card's graphic area while there is nothing to draw yet.
struct PulseCardNote: View {
    @Environment(\.lofi) private var theme
    let text: String

    var body: some View {
        Text(text)
            .font(LofiFont.label(10, weight: .regular))
            .foregroundStyle(theme.muted)
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.8)
    }
}

/// Current load and its recent history. The chart turns to the signal color while the Mac runs hot,
/// because that is when the load matters.
struct CPUCard: View {
    @Environment(\.lofi) private var theme
    let readings: PulseReadings

    var body: some View {
        let isHot = readings.thermal?.needsAttention == true
        let tint = isHot ? theme.signal : theme.positive
        PulseCard(
            systemImage: isHot ? "thermometer.high" : "cpu",
            reading: readings.cpuLoad.map(PulseFormat.percent),
            tint: tint
        ) {
            if readings.cpuHistory.isEmpty {
                PulseCardNote(text: "Measuring...")
            } else {
                CPUHistoryChart(history: readings.cpuHistory, sampleCount: readings.cpuSampleCount, tint: tint)
            }
        }
        .accessibilityLabel("CPU")
        .accessibilityValue(accessibilityValue)
        .help(readings.thermal.map { "Temperature: \($0.label)" } ?? "CPU load")
    }

    private var accessibilityValue: String {
        let load = readings.cpuLoad.map(PulseFormat.percent) ?? "Measuring"
        return readings.thermal.map { "\(load), temperature \($0.label)" } ?? load
    }
}

/// A line with a soft fill under it. One spring per sample scrolls the strip a step to the left; it ends
/// when the new point reaches the right edge, and nothing runs between samples.
private struct CPUHistoryChart: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let history: [Double]
    let sampleCount: Int
    let tint: Color

    var body: some View {
        ZStack {
            sparkline(.area)
                .fill(PulseTint.fade(tint, from: 0.32, to: 0))
            sparkline(.line)
                .stroke(tint, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
        }
        // Keeps the stroke inside the band at 0% and 100%.
        .padding(.vertical, 1)
        // The incoming point waits just past the right edge until the strip scrolls it in.
        .clipped()
        .animation(reduceMotion ? nil : .notchTab, value: sampleCount)
    }

    private func sparkline(_ outline: PulseSparkline.Outline) -> PulseSparkline {
        PulseSparkline(
            values: history, capacity: PulseReadings.historyCapacity, outline: outline,
            sampleCount: sampleCount, settledSampleCount: Double(sampleCount)
        )
    }
}

/// The battery as a tank that fills to its charge level.
struct BatteryCard: View {
    @Environment(\.lofi) private var theme
    /// Nil on a Mac without a battery.
    let battery: PowerSourceSnapshot?

    var body: some View {
        if let battery {
            let tint = battery.isRunningLow ? theme.signal : theme.energy
            PulseCard(systemImage: glyph(for: battery), reading: "\(battery.level)%", tint: tint) {
                LevelGauge(share: Double(battery.level) / 100, tint: tint)
            }
            .accessibilityLabel("Battery")
            .accessibilityValue(PulseFormat.battery(battery))
            .help("Battery: \(PulseFormat.battery(battery))")
        } else {
            PulseCard(systemImage: "powerplug", reading: nil, tint: theme.muted) {
                PulseCardNote(text: "No battery")
            }
            .accessibilityLabel("Battery")
            .accessibilityValue("No battery")
        }
    }

    private func glyph(for battery: PowerSourceSnapshot) -> String {
        if battery.isCharging { return "battery.100percent.bolt" }
        switch battery.level {
        case ..<13: return "battery.0percent"
        case ..<38: return "battery.25percent"
        case ..<63: return "battery.50percent"
        case ..<88: return "battery.75percent"
        default: return "battery.100percent"
        }
    }
}

/// Memory in use as a share of what the Mac has. Shown as a third card when the widget is wide enough.
struct MemoryCard: View {
    @Environment(\.lofi) private var theme
    let usage: MemoryUsage?
    let needsAttention: Bool

    var body: some View {
        let tint = needsAttention ? theme.signal : theme.text
        PulseCard(systemImage: "memorychip", reading: usage.map { PulseFormat.percent($0.usedShare) }, tint: tint) {
            if let usage {
                LevelGauge(share: usage.usedShare, tint: needsAttention ? theme.signal : theme.muted)
            } else {
                PulseCardNote(text: "Measuring...")
            }
        }
        .accessibilityLabel("Memory")
        .accessibilityValue(usage.map { PulseFormat.memory($0) } ?? "Measuring")
        .help(usage.map { "Memory: \(PulseFormat.memory($0))" } ?? "Memory")
    }
}

/// A fill that rises from the bottom of the card to `share`, with a bright line along its surface.
/// A change of level moves it with one spring.
private struct LevelGauge: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let share: Double
    let tint: Color

    var body: some View {
        GeometryReader { proxy in
            let height = max(proxy.size.height * min(max(share, 0), 1), 1.5)
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                Rectangle()
                    .fill(PulseTint.fade(tint, from: 0.38, to: 0.1))
                    .overlay(alignment: .top) { Rectangle().fill(tint).frame(height: 1.5) }
                    .frame(height: height)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        .animation(reduceMotion ? nil : .notchTab, value: share)
    }
}
