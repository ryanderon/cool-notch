import SwiftUI

/// The voices a live activity wing can speak in. The wings sit on pure black beside the hardware
/// notch, so they carry no fills: tone alone says whether something needs attention.
enum ActivityTone: Equatable {
    /// Plain state: a count, a device, a charger coming off.
    case plain
    /// The point of the activity: an update is ready, a timer is done.
    case accent
    /// A healthy change of state: charging, connected.
    case positive
    /// A battery level.
    case energy
    /// Needs the user soon: low battery, an event about to start.
    case signal
    /// Gone or switched off: a device that disconnected.
    case quiet
}

extension LofiTheme {
    func color(for tone: ActivityTone) -> Color {
        switch tone {
        case .plain: text
        case .accent: accent
        case .positive: positive
        case .energy: energy
        case .signal: signal
        case .quiet: muted
        }
    }
}

extension LiveActivity {
    /// The tone of both wings. Only a low battery and an imminent event ask for attention.
    var tone: ActivityTone {
        switch self {
        case .media, .filesTray, .claudeCode: .plain
        case .volume(let event): event.isSilent ? .quiet : .plain
        case .brightness: .plain
        case .calendar: .signal
        case .newUpdate, .timerEnded: .accent
        case .bluetooth(let event): event.isConnected ? .positive : .quiet
        case .battery(let event): event.tone
        }
    }
}

extension BatteryEvent {
    var tone: ActivityTone {
        switch reason {
        case .pluggedIn: .positive
        case .unplugged: .plain
        case .low: .signal
        }
    }

    /// The percentage beside the icon: the energy color, unless the level itself is the warning.
    var levelTone: ActivityTone {
        reason == .low ? .signal : .energy
    }

    var systemImage: String {
        switch reason {
        case .pluggedIn: "battery.100percent.bolt"
        case .unplugged: level > 50 ? "battery.75percent" : "battery.50percent"
        case .low: "battery.25percent"
        }
    }
}

extension BluetoothDeviceEvent.DeviceKind {
    var systemImage: String {
        switch self {
        case .headphones: "airpodspro"
        case .keyboard: "keyboard"
        case .mouse: "computermouse"
        case .other: "wave.3.right"
        }
    }
}

struct ActivityIcon: View {
    @Environment(\.lofi) private var theme
    let systemImage: String
    let tone: ActivityTone

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(theme.color(for: tone))
    }
}

/// A level from empty to full in a wing: the volume. The fill slides to each new level and stops there.
struct ActivityLevelBar: View {
    static let size = CGSize(width: 46, height: 4)

    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 0 to 1.
    let level: Double
    let tone: ActivityTone

    var body: some View {
        Capsule()
            .fill(theme.line)
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(theme.color(for: tone))
                    .frame(width: Self.size.width * min(max(level, 0), 1))
            }
            .frame(width: Self.size.width, height: Self.size.height)
            .clipShape(Capsule())
            .animation(reduceMotion ? .smooth(duration: 0.15) : .notchHover, value: level)
    }
}

/// Short figures in a wing: a count, a percentage, a start time.
struct ActivityText: View {
    @Environment(\.lofi) private var theme
    let text: String
    let tone: ActivityTone

    var body: some View {
        Text(text)
            .font(LofiFont.counter(12, weight: .semibold))
            .foregroundStyle(theme.color(for: tone))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }
}
