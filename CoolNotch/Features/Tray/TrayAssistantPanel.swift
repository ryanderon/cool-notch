import AppKit
import SwiftUI

/// Replaces the shelf while the on-device assistant works on a tray file, and shows its reply.
struct TrayAssistantPanel: View {
    @Environment(AppModel.self) private var model
    @Environment(\.lofi) private var theme
    let assistant: TrayAssistant

    var body: some View {
        VStack(alignment: .leading, spacing: LofiMetric.gap) {
            HStack(spacing: LofiMetric.gap) {
                WidgetTitle(text: title)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Button(action: assistant.dismiss) { Image(systemName: "xmark") }
                    .buttonStyle(NotchIconButtonStyle(size: 20))
                    .help("Back to the Tray")
                    .accessibilityLabel("Close")
            }
            content
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .lofiCard()
    }

    private var title: String {
        switch assistant.state {
        case .working(let fileName, let action), .finished(let fileName, let action, _, _):
            "\(action.title) · \(fileName)"
        case .failed: "Apple Intelligence"
        case .idle: ""
        }
    }

    @ViewBuilder private var content: some View {
        switch assistant.state {
        case .working(_, let action):
            TrayAssistantProgress(caption: action.progressCaption)
        case .finished(_, _, let reply, let todos):
            TrayAssistantReply(reply: reply, todos: todos) { addTodos(todos) }
        case .failed(let message, let needsSetup):
            WidgetMessage(
                systemImage: "exclamationmark.circle",
                message: message,
                actionTitle: needsSetup ? "Open Settings" : nil,
                action: needsSetup ? { model.openSettings(showing: .intelligence) } : nil
            )
        case .idle:
            EmptyView()
        }
    }

    private func addTodos(_ todos: [String]) {
        todos.forEach { model.todos.add(title: $0) }
        assistant.dismiss()
        model.eyeTracker.play(.happy)
    }
}

/// The spinner only exists while a request is running; the reply, a failure, or closing the panel removes it.
private struct TrayAssistantProgress: View {
    let caption: String

    var body: some View {
        VStack(spacing: LofiMetric.gap) {
            ProgressView()
                .controlSize(.small)
            WidgetCaption(text: caption)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct TrayAssistantReply: View {
    @Environment(\.lofi) private var theme
    let reply: String
    let todos: [String]
    let addTodos: () -> Void

    var body: some View {
        ScrollView {
            Text(reply)
                .font(LofiFont.label(13, weight: .regular))
                .foregroundStyle(theme.text)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        HStack(spacing: LofiMetric.gap) {
            Button("Copy", action: copyReply)
                .buttonStyle(NotchButtonStyle())
            if !todos.isEmpty {
                Button("Add \(todos.count) To-dos", action: addTodos)
                    .buttonStyle(NotchButtonStyle(isProminent: true))
            }
        }
    }

    private func copyReply() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(reply, forType: .string)
    }
}

private extension TrayAssistantAction {
    /// Says what the wait is for, so the spinner is never the only thing on screen.
    var progressCaption: String {
        switch self {
        case .summarize: "Reading the file and writing a summary..."
        case .translate: "Reading the file and translating it..."
        case .makeTodos: "Reading the file for things to do..."
        }
    }
}
