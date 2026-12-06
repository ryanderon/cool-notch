import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct ClaudeHubTests {
    private func event(_ kind: ClaudeHookEvent.Kind, session: String = "a") -> ClaudeHookEvent {
        ClaudeHookEvent(sessionID: session, workingDirectory: "/Users/me/notch", kind: kind)
    }

    @Test func changesAreReportedAndListed() {
        let hub = ClaudeHub()
        var changes: [ClaudeCodeStatus] = []
        hub.sessionDidChange = { changes.append($0) }

        hub.receive(event(.promptSubmitted))
        hub.receive(event(.promptSubmitted))
        hub.receive(event(.turnFinished))

        #expect(changes.map(\.phase) == [.working, .finished])
        #expect(hub.sessions.map(\.phase) == [.finished])
        #expect(hub.activity(afterChangeTo: "a")?.phase == .finished)
    }

    @Test func endedSessionIsReportedAndRemoved() {
        let hub = ClaudeHub()
        var ended: [String] = []
        hub.sessionDidEnd = { ended.append($0) }
        hub.receive(event(.promptSubmitted))

        hub.receive(event(.sessionEnded))
        hub.receive(event(.sessionEnded))

        #expect(ended == ["a"])
        #expect(hub.sessions.isEmpty)
    }

    @Test func forgettingSessionsEmptiesTheList() {
        let hub = ClaudeHub()
        hub.receive(event(.promptSubmitted))

        hub.forgetSessions()

        #expect(hub.sessions.isEmpty)
        #expect(hub.activity(afterChangeTo: "a") == nil)
    }

    @Test func socketPathFitsASocketAddress() {
        #expect(ClaudeHub.socketPath.hasSuffix("/CoolNotch/claude-hooks.sock"))
        #expect(ClaudeHub.socketPath.utf8.count < 104)
    }

    @Test func phasesMapToActivityLifetimeAndGlow() {
        #expect(ClaudeCodeStatus.Phase.working.activityLifetime == .ongoing)
        #expect(ClaudeCodeStatus.Phase.needsPermission.activityLifetime == .ongoing)
        #expect(ClaudeCodeStatus.Phase.finished.activityLifetime == .transient)
        #expect(ClaudeCodeStatus.Phase.waitingForInput.activityLifetime == .transient)
        #expect(ClaudeCodeStatus.Phase.needsPermission.attentionTone == .signal)
        #expect(ClaudeCodeStatus.Phase.finished.attentionTone == .accent)
        #expect(ClaudeCodeStatus.Phase.working.attentionTone == nil)
    }

    @Test func settingsDefaultToListeningAndTheDefaultModel() throws {
        let defaults = try makeIsolatedDefaults()
        let settings = ClaudeSettings(defaults: defaults)
        #expect(settings.isCodeIntegrationEnabled)
        #expect(settings.chatModel == .opus)

        settings.isCodeIntegrationEnabled = false
        settings.chatModel = .haiku

        let reloaded = ClaudeSettings(defaults: defaults)
        #expect(!reloaded.isCodeIntegrationEnabled)
        #expect(reloaded.chatModel == .haiku)
        reloaded.resetToDefaults()
        #expect(ClaudeSettings(defaults: defaults).chatModel == .opus)
    }
}
