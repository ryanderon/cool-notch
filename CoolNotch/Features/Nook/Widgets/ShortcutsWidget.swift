import OSLog
import SwiftUI

struct ShortcutsWidget: View {
    /// A failure stays on screen this long, then the buttons come back.
    private static let failureDuration: Duration = .seconds(5)
    private static let columns = [GridItem(.flexible(), spacing: LofiMetric.gap), GridItem(.flexible())]

    @Environment(AppModel.self) private var model
    @State private var runningShortcut: String?
    @State private var failedShortcut: String?

    var body: some View {
        let names = model.settings.nook.shortcutNames
        VStack(spacing: LofiMetric.gap) {
            WidgetTitle(text: "Shortcuts")
                .frame(height: WidgetRhythm.titleRowHeight)
            if names.isEmpty {
                WidgetMessage(
                    systemImage: "square.stack.3d.up",
                    message: "Choose your shortcuts in settings.",
                    actionTitle: "Choose Shortcuts",
                    action: { model.openSettings(showing: .nook) }
                )
            } else if let failedShortcut {
                WidgetMessage(
                    systemImage: "exclamationmark.triangle",
                    message: "\(failedShortcut) did not finish",
                    actionTitle: "Open Shortcuts",
                    action: openShortcutsApp
                )
            } else {
                ScrollView {
                    LazyVGrid(columns: Self.columns, spacing: LofiMetric.gap) {
                        ForEach(names, id: \.self) { name in
                            ShortcutButton(name: name, isRunning: runningShortcut == name) { run(name) }
                        }
                    }
                }
                .scrollIndicators(.never)
                // A two-line name needs a tile; a capsule that tall would look like a lozenge.
                .environment(\.notchButtonShape, .roundedRectangle)
            }
        }
        .task(id: failedShortcut) { await dismissFailure() }
    }

    private func run(_ name: String) {
        runningShortcut = name
        Task {
            do {
                try await ShortcutsRunner.run(named: name)
            } catch {
                let reason = String(describing: error)
                Logger.services.error("Shortcut \(name, privacy: .public) failed: \(reason, privacy: .public)")
                failedShortcut = name
            }
            runningShortcut = nil
        }
    }

    /// Stop point: runs once per failure and ends after the message has been shown, or when the nook closes.
    private func dismissFailure() async {
        guard failedShortcut != nil else { return }
        do {
            try await Task.sleep(for: Self.failureDuration)
        } catch {
            return // The widget went away or another shortcut failed; that failure gets its own wait.
        }
        failedShortcut = nil
    }

    private func openShortcutsApp() {
        failedShortcut = nil
        let workspace = NSWorkspace.shared
        guard let url = workspace.urlForApplication(withBundleIdentifier: "com.apple.shortcuts") else { return }
        workspace.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }
}

private struct ShortcutButton: View {
    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let name: String
    let isRunning: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if isRunning {
                    Image(systemName: "hourglass")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(theme.muted)
                        .transition(.scale(scale: 0.5).combined(with: .opacity))
                }
                Text(name)
                    .font(LofiFont.label(12))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: 28)
        }
        .buttonStyle(NotchButtonStyle())
        .disabled(isRunning)
        // The hourglass pops in when a run starts and out when it ends: one spring each way.
        .animation(reduceMotion ? nil : .notchTab, value: isRunning)
        .help(isRunning ? "Running \(name)" : "Run \(name)")
    }
}
