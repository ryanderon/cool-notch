import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct ClaudeProgressRosterTests {
    @Test func theSessionThatNeedsTheUserMostIsTheHeadline() {
        let roster = ClaudeProgressRoster(sessions: [
            .sample(.working, detail: "Bash", session: "busy"),
            .sample(.needsPermission, detail: "Edit", session: "asking"),
            .sample(.finished, session: "done")
        ])
        #expect(roster.headline?.sessionID == "asking")
        #expect(roster.others.map(\.sessionID) == ["busy", "done"])
    }

    @Test func equallyUrgentSessionsKeepTheFirstOneAsHeadline() {
        let roster = ClaudeProgressRoster(sessions: [
            .sample(.working, session: "first"),
            .sample(.working, session: "second")
        ])
        #expect(roster.headline?.sessionID == "first")
        #expect(roster.others.map(\.sessionID) == ["second"])
    }

    @Test func aLoneIdleSessionIsStillShown() {
        let roster = ClaudeProgressRoster(sessions: [.sample(.idle, session: "new")])
        #expect(roster.headline?.sessionID == "new")
        #expect(roster.others.isEmpty)
    }

    @Test func noSessionsMeansNoHeadline() {
        let roster = ClaudeProgressRoster(sessions: [])
        #expect(roster.headline == nil)
        #expect(roster.others.isEmpty)
    }

    @Test func anEmptyPaneNamesItsCauseAndOffersTheFix() {
        #expect(ClaudeProgressVacancy(isIntegrationEnabled: false, hooks: .installed) == .turnedOff)
        #expect(ClaudeProgressVacancy(isIntegrationEnabled: true, hooks: .unknown) == .checkingHooks)
        #expect(ClaudeProgressVacancy(isIntegrationEnabled: true, hooks: .notInstalled) == .hooksMissing)
        #expect(ClaudeProgressVacancy(isIntegrationEnabled: true, hooks: .outdated) == .hooksOutdated)
        #expect(ClaudeProgressVacancy(isIntegrationEnabled: true, hooks: .unreadable) == .hooksUnreadable)
        #expect(ClaudeProgressVacancy(isIntegrationEnabled: true, hooks: .installed) == .noSessions)

        #expect(ClaudeProgressVacancy.hooksMissing.actionTitle == "Install Hooks")
        #expect(ClaudeProgressVacancy.hooksOutdated.actionTitle == "Update Hooks")
        #expect(ClaudeProgressVacancy.turnedOff.actionTitle == "Open Settings")
        #expect(ClaudeProgressVacancy.noSessions.actionTitle == nil)
        #expect(ClaudeProgressVacancy.checkingHooks.actionTitle == nil)
    }

    @Test func theTabOpensOnProgressUnlessOnlyAConversationIsWaiting() {
        #expect(ClaudePane.initial(hasSessions: false, hasConversation: false) == .progress)
        #expect(ClaudePane.initial(hasSessions: true, hasConversation: true) == .progress)
        #expect(ClaudePane.initial(hasSessions: true, hasConversation: false) == .progress)
        #expect(ClaudePane.initial(hasSessions: false, hasConversation: true) == .chat)
    }
}
