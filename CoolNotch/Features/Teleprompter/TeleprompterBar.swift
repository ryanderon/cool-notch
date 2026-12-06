import SwiftUI

/// The bar row: transport on the left wing, pace on the right, the hardware notch between them. Settings and
/// Close live in the tab bar that appears under the panel while the pointer is on it.
struct TeleprompterBar: View {
    @Environment(AppModel.self) private var model
    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let layout: NotchLayout
    let canPlay: Bool
    let paste: () -> Void

    private var store: TeleprompterStore { model.teleprompter }
    private var settings: TeleprompterSettings { model.settings.teleprompter }

    var body: some View {
        HStack(spacing: 0) {
            transport
                .frame(maxWidth: .infinity, alignment: .leading)
            Color.clear.frame(width: layout.notchSize.width)
            pace
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .frame(height: layout.barHeight)
        .padding(.horizontal, layout.contentPadding)
    }

    private var transport: some View {
        HStack(spacing: LofiMetric.gap) {
            BarButton(
                systemImage: store.phase.isRunning ? "pause.fill" : "play.fill",
                help: store.phase.isRunning ? "Pause" : "Play",
                tint: theme.accent,
                action: togglePlayback
            )
            .disabled(!canPlay)
            BarButton(systemImage: "backward.end.fill", help: "Back to the Start", action: store.rewind)
                .disabled(!canPlay || store.phase == .ready)
            BarButton(systemImage: "doc.on.clipboard", help: "Paste Script from the Clipboard", action: paste)
        }
    }

    private var pace: some View {
        HStack(spacing: LofiMetric.gap) {
            BarButton(systemImage: "minus", help: "Slower") {
                settings.wordsPerMinute = TeleprompterPace.slower(than: settings.wordsPerMinute)
            }
            .disabled(settings.wordsPerMinute <= TeleprompterPace.range.lowerBound)
            paceReadout
            BarButton(systemImage: "plus", help: "Faster") {
                settings.wordsPerMinute = TeleprompterPace.faster(than: settings.wordsPerMinute)
            }
            .disabled(settings.wordsPerMinute >= TeleprompterPace.range.upperBound)
        }
    }

    /// Fixed width, so the buttons around it stay put while the digits roll to the new speed.
    private var paceReadout: some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text("\(settings.wordsPerMinute)")
                .font(LofiFont.counter(13))
                .foregroundStyle(theme.text)
                .contentTransition(.numericText(value: Double(settings.wordsPerMinute)))
            Text("WPM")
                .font(LofiFont.label(10))
                .foregroundStyle(theme.muted)
        }
        .frame(width: 58)
        .animation(reduceMotion ? .smooth(duration: 0.15) : .notchTab, value: settings.wordsPerMinute)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(settings.wordsPerMinute) words per minute")
    }

    private func togglePlayback() {
        store.phase = store.phase.toggled(countdownLength: settings.countdownLength)
    }
}

private struct BarButton: View {
    @Environment(\.lofi) private var theme
    let systemImage: String
    let help: String
    /// Only the play button carries the accent; nil keeps the quiet text tone.
    var tint: Color?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .foregroundStyle(tint ?? theme.text)
                // Play and pause swap in place instead of cutting.
                .contentTransition(.symbolEffect(.replace))
                .animation(.notchPress, value: systemImage)
        }
        .buttonStyle(NotchIconButtonStyle(size: 24))
        .help(help)
        .accessibilityLabel(help)
    }
}
