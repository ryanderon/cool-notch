import Foundation
import Observation

extension AppModel {
    /// Wires Claude events into the coordinator. Called once from `start()`.
    func connectClaudeEvents() {
        claude.sessionDidChange = { [weak self] status in
            self?.claudeSessionDidChange(status)
        }
        claude.sessionDidEnd = { [weak self] sessionID in
            self?.claudeSessionDidEnd(sessionID)
        }
    }

    /// Loops that turn Claude on and off as its settings change; they live for the app's lifetime.
    func claudeLifecycleObservations() -> [Task<Void, Never>] {
        let claudeSettings = settings.claude
        return [
            Task { [weak self] in
                for await isEnabled in Observations({ claudeSettings.isCodeIntegrationEnabled }) {
                    self?.updateClaudeCodeListening(isEnabled: isEnabled)
                }
            },
            Task { [weak self] in
                for await window in Observations({ claudeSettings.answerWindow }) {
                    self?.claude.answerWindow = window
                }
            }
        ]
    }

    /// Answers the session's permission request from the notch.
    func answerClaudePermission(for sessionID: String, with decision: ClaudePermissionDecision) {
        claude.answer(sessionID, with: decision)
    }

    /// Clears the session list by hand, for sessions whose terminal was killed before they could say goodbye.
    func forgetClaudeSessions() {
        claude.forgetSessions()
        coordinator.end(.claudeCode)
    }

    private func updateClaudeCodeListening(isEnabled: Bool) {
        if isEnabled {
            claude.start()
        } else {
            claude.stop()
            coordinator.end(.claudeCode)
        }
    }

    private func claudeSessionDidChange(_ status: ClaudeCodeStatus) {
        if let shown = claude.activity(afterChangeTo: status.sessionID) {
            coordinator.post(.claudeCode(shown), lifetime: shown.phase.activityLifetime)
        }
        // The glow belongs to the live activity; with the activity switched off it would point at nothing.
        if let tone = status.phase.attentionTone, settings.liveActivities.isKindEnabled(.claudeCode) {
            coordinator.requestAttention(tone)
        }
    }

    /// The ended session may be the one in the notch, so the activity is either handed to a session that is
    /// still busy or removed.
    private func claudeSessionDidEnd(_ sessionID: String) {
        if let shown = claude.activity(afterChangeTo: sessionID) {
            coordinator.post(.claudeCode(shown), lifetime: shown.phase.activityLifetime)
        } else {
            coordinator.end(.claudeCode)
        }
    }
}
