import Foundation
import Observation
import OSLog

/// What the assistant can do with a Tray file.
enum TrayAssistantAction: Equatable, Identifiable {
    case summarize
    case translate(into: Locale.Language)
    case makeTodos

    var id: String { title }

    var title: String {
        switch self {
        case .summarize: "Summarize"
        case .translate(let language): "Translate to \(OnDeviceTranslator.displayName(of: language))"
        case .makeTodos: "Make To-dos"
        }
    }

    var systemImage: String {
        switch self {
        case .summarize: "text.quote"
        case .translate: "character.bubble"
        case .makeTodos: "checklist"
        }
    }

    /// English, plus the Mac's own language when that isn't English.
    static func available(systemLanguage: Locale.Language) -> [TrayAssistantAction] {
        var actions: [TrayAssistantAction] = [.summarize, .translate(into: OnDeviceTranslator.english)]
        if !OnDeviceTranslator.isSameLanguage(systemLanguage, OnDeviceTranslator.english) {
            actions.append(.translate(into: systemLanguage))
        }
        actions.append(.makeTodos)
        return actions
    }
}

/// Runs one assistant request for the Tray at a time and holds its result for the panel. The request is the
/// stop point: it ends when the reply arrives, fails, or the panel is dismissed.
@Observable
final class TrayAssistant {
    enum State: Equatable {
        case idle
        case working(fileName: String, action: TrayAssistantAction)
        case finished(fileName: String, action: TrayAssistantAction, reply: String, todos: [String])
        /// `needsSetup` is true when downloading a translation language in Settings would fix it.
        case failed(message: String, needsSetup: Bool)
    }

    private(set) var state = State.idle
    @ObservationIgnored private var request: Task<Void, Never>?

    func run(_ action: TrayAssistantAction, on url: URL) {
        request?.cancel()
        let fileName = url.lastPathComponent
        state = .working(fileName: fileName, action: action)
        request = Task { [weak self] in
            do {
                let text = try await DocumentTextReader.text(of: url, limit: OnDeviceAssistant.maximumInputCharacters)
                let result = try await Self.perform(action, on: text)
                guard !Task.isCancelled else { return }
                self?.state = .finished(fileName: fileName, action: action, reply: result.reply, todos: result.todos)
            } catch {
                guard !Task.isCancelled else { return }
                Logger.app.info("Tray assistant failed: \(String(describing: error), privacy: .public)")
                let needsSetup = if case AssistantError.translationNotInstalled = error { true } else { false }
                self?.state = .failed(message: AssistantErrorMessage.text(for: error), needsSetup: needsSetup)
            }
        }
    }

    func dismiss() {
        request?.cancel()
        request = nil
        state = .idle
    }

    private static func perform(_ action: TrayAssistantAction, on text: String) async throws -> (reply: String, todos: [String]) {
        switch action {
        case .summarize:
            return (try await OnDeviceAssistant.summarize(text), [])
        case .translate(let language):
            return (try await OnDeviceAssistant.translate(text, into: language), [])
        case .makeTodos:
            let todos = try await OnDeviceAssistant.actionItems(in: text)
            return (todos.isEmpty ? "No tasks found in this file." : todos.map { "• \($0)" }.joined(separator: "\n"), todos)
        }
    }
}

/// What the user reads when an assistant request fails, for the Tray and the pet chat alike.
enum AssistantErrorMessage {
    static func text(for error: Error) -> String {
        switch error {
        case AssistantError.unavailable(let reason): reason
        case AssistantError.textTooLong: "This is too long to process."
        case AssistantError.translationNotInstalled(let language):
            "Apple Intelligence doesn't read \(language) yet. Download \(language) in CoolNotch Settings › Intelligence "
                + "and CoolNotch will translate it on the fly."
        case AssistantError.unsupportedLanguage: "This language isn't supported yet."
        case DocumentTextError.unsupportedType: "This kind of file can't be read."
        case DocumentTextError.noText: "This file has no readable text."
        default: "Something went wrong. Please try again."
        }
    }
}
