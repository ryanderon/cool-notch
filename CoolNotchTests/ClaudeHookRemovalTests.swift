import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct ClaudeHookRemovalTests {
    private let socketPath = "/Users/me/App Support/CoolNotch/claude-hooks.sock"

    /// A settings file as a user might have it: unrelated keys, a hook of their own, a number with a fraction.
    private let existingSettings = """
        {
          "model": "opus",
          "permissions": {
            "allow": [
              "Bash(npm test:*)"
            ]
          },
          "cleanupPeriodDays": 0.5,
          "hooks": {
            "PreToolUse": [
              {
                "matcher": "Bash",
                "hooks": [
                  {
                    "type": "command",
                    "command": "~/bin/audit.sh"
                  }
                ]
              }
            ],
            "PostCompact": []
          },
          "env": {
            "FOO": "bar"
          }
        }

        """

    private func parse(_ text: String) throws -> OrderedJSON {
        try OrderedJSON(parsing: Data(text.utf8))
    }

    private func ownHandlerCount(in settings: OrderedJSON) -> Int {
        settings.prettyPrinted().components(separatedBy: ClaudeHookConfiguration.socketMarker).count - 1
    }

    // MARK: Remove

    @Test func removingAfterInstallingRestoresTheOriginalDocument() throws {
        let original = try parse(existingSettings)
        let installed = try ClaudeHookConfiguration.installing(socketPath: socketPath, into: original)

        let removed = try ClaudeHookConfiguration.removing(from: installed)

        #expect(removed == original)
        #expect(removed.prettyPrinted() == existingSettings)
    }

    @Test func removingFromAFileThatOnlyHadOurHooksLeavesNoHooksKey() throws {
        let installed = try ClaudeHookConfiguration.installing(socketPath: socketPath, into: try parse(#"{"model":"opus"}"#))

        let removed = try ClaudeHookConfiguration.removing(from: installed)

        #expect(removed == (try parse(#"{"model":"opus"}"#)))
    }

    @Test func removingLeavesAHandlerThatSharesOurGroup() throws {
        let shared = try parse("""
            {"hooks":{"Stop":[{"hooks":[
              {"type":"command","command":"say done"},
              {"type":"command","command":"nc -U /x/CoolNotch/claude-hooks.sock"}
            ]}]}}
            """)

        let removed = try ClaudeHookConfiguration.removing(from: shared)

        #expect(removed == (try parse(#"{"hooks":{"Stop":[{"hooks":[{"type":"command","command":"say done"}]}]}}"#)))
    }

    @Test func removingWhenNothingIsInstalledChangesNothing() throws {
        let original = try parse(existingSettings)

        let empty = try parse("{}")
        let emptyHooks = try parse(#"{"hooks":{}}"#)

        #expect(try ClaudeHookConfiguration.removing(from: original) == original)
        #expect(try ClaudeHookConfiguration.removing(from: empty) == empty)
        #expect(try ClaudeHookConfiguration.removing(from: emptyHooks) == emptyHooks)
    }

    @Test func removingLeavesEntriesOfAnUnknownShapeAlone() throws {
        let odd = try parse(#"{"hooks":{"Stop":"not an array","Other":[{"matcher":"x"}]}}"#)

        #expect(try ClaudeHookConfiguration.removing(from: odd) == odd)
    }

    // MARK: State

    @Test func stateIsNotInstalledWithoutAnyOfOurHandlers() throws {
        #expect(ClaudeHookConfiguration.state(of: nil, socketPath: socketPath) == .notInstalled)
        #expect(ClaudeHookConfiguration.state(of: try parse(existingSettings), socketPath: socketPath) == .notInstalled)
    }

    @Test func stateIsOutdatedWhenOnlySomeEventsAreHooked() throws {
        let installed = try ClaudeHookConfiguration.installing(socketPath: socketPath, into: nil)
        let hooks = try #require(installed["hooks"])

        let partial = installed.setting("hooks", to: hooks.setting("Stop", to: nil))

        #expect(ClaudeHookConfiguration.state(of: partial, socketPath: socketPath) == .outdated)
    }

    @Test func stateIsInstalledWhateverOrderTheEventsAreIn() throws {
        let installed = try ClaudeHookConfiguration.installing(socketPath: socketPath, into: nil)
        let events = try #require(installed["hooks"]?.members)

        let reordered = installed.setting("hooks", to: .object(events.reversed()))

        #expect(ClaudeHookConfiguration.state(of: reordered, socketPath: socketPath) == .installed)
    }
}
