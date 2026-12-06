import Foundation
import Observation
import OSLog

/// Installs and removes CoolNotch's hooks in Claude Code's user settings, and reports what is there now.
/// The settings file is only ever touched from `install()` and `remove()`, which the user triggers.
@Observable
final class ClaudeHookInstaller {
    enum State: Equatable {
        /// The file has not been looked at yet; that happens when the Claude settings open.
        case unknown
        case installed
        case outdated
        case notInstalled
        /// The settings file exists but is not something CoolNotch can safely edit.
        case unreadable
    }

    private(set) var state: State = .unknown
    /// Why the last install or remove did nothing, in words for the Settings window.
    private(set) var lastFailure: String?

    @ObservationIgnored private let file: ClaudeSettingsFile
    @ObservationIgnored private let socketPath: String

    init(file: ClaudeSettingsFile = .user, socketPath: String) {
        self.file = file
        self.socketPath = socketPath
    }

    func refresh() {
        do {
            state = Self.state(for: ClaudeHookConfiguration.state(of: try file.read(), socketPath: socketPath))
        } catch {
            Logger.services.error("Claude settings are unreadable: \(String(describing: error), privacy: .public)")
            state = .unreadable
        }
    }

    func install() {
        rewrite { [socketPath] in try ClaudeHookConfiguration.installing(socketPath: socketPath, into: $0) }
    }

    func remove() {
        rewrite { settings in try settings.map(ClaudeHookConfiguration.removing(from:)) }
    }

    /// Writes only when the edit changes the document, so a repeated click leaves no extra backup behind.
    private func rewrite(_ edit: (OrderedJSON?) throws -> OrderedJSON?) {
        do {
            let current = try file.read()
            if let edited = try edit(current), edited != current {
                try file.write(edited)
            }
            lastFailure = nil
        } catch {
            Logger.services.error("Claude hooks were not changed: \(String(describing: error), privacy: .public)")
            lastFailure = Self.explanation(of: error)
        }
        refresh()
    }

    private static func state(for state: ClaudeHookConfiguration.State) -> State {
        switch state {
        case .installed: .installed
        case .outdated: .outdated
        case .notInstalled: .notInstalled
        }
    }

    private static func explanation(of error: any Error) -> String {
        switch error {
        case is OrderedJSONError:
            "The settings file is not valid JSON, so it was left untouched. Fix it by hand, then try again."
        case ClaudeHookConfigurationError.unexpectedShape(let part):
            "The \"\(part)\" entry in the settings file has an unexpected shape, so the file was left untouched."
        default:
            "The settings file could not be changed: \(error.localizedDescription)"
        }
    }
}
