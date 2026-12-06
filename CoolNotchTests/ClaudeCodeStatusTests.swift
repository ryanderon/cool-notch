import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct ClaudeCodeStatusTests {
    @Test func summaryNamesTheToolOnlyWhileItMatters() {
        #expect(ClaudeCodeStatus.sample(.working, detail: "Bash").summary == "Running Bash")
        #expect(ClaudeCodeStatus.sample(.working).summary == "Working")
        #expect(ClaudeCodeStatus.sample(.needsPermission, detail: "Edit").summary == "Allow Edit?")
        #expect(ClaudeCodeStatus.sample(.needsPermission).summary == "Waiting for permission")
        #expect(ClaudeCodeStatus.sample(.finished, detail: "Bash").summary == "Finished")
        #expect(ClaudeCodeStatus.sample(.waitingForInput).summary == "Waiting for you")
        #expect(ClaudeCodeStatus.sample(.idle).summary == "Ready")
    }

    @Test func wingLabelFitsBesideTheNotch() {
        #expect(ClaudeCodeStatus.sample(.working, detail: "WebFetch").wingLabel == "WebFetch")
        #expect(ClaudeCodeStatus.sample(.working).wingLabel == "Working")
        #expect(ClaudeCodeStatus.sample(.needsPermission, detail: "Bash").wingLabel == "Allow?")
        #expect(ClaudeCodeStatus.sample(.waitingForInput).wingLabel == "Your turn")
        #expect(ClaudeCodeStatus.sample(.finished).wingLabel == "Done")
    }

    @Test func aToolCountsOnlyWhileTheSessionIsBusyWithIt() {
        #expect(ClaudeCodeStatus.sample(.working, detail: "Bash").activeTool == "Bash")
        #expect(ClaudeCodeStatus.sample(.needsPermission, detail: "Edit").activeTool == "Edit")
        #expect(ClaudeCodeStatus.sample(.finished, detail: "Bash").activeTool == nil)
        #expect(ClaudeCodeStatus.sample(.working).activeTool == nil)
    }

    @Test func stepCaptionNamesTheStateWithoutRepeatingTheTitle() {
        #expect(ClaudeCodeStatus.sample(.working, detail: "Bash").stepCaption == "Running")
        #expect(ClaudeCodeStatus.sample(.working).stepCaption == "Thinking")
        #expect(ClaudeCodeStatus.sample(.needsPermission, detail: "Edit").stepCaption == "Waiting for permission")
        #expect(ClaudeCodeStatus.sample(.needsPermission).stepCaption == "Answer in Claude Code")
        #expect(ClaudeCodeStatus.sample(.waitingForInput).stepCaption == "Reply in Claude Code")
        #expect(ClaudeCodeStatus.sample(.finished).stepCaption == "Turn complete")
        #expect(ClaudeCodeStatus.sample(.idle).stepCaption == "No prompt yet")
    }
}
