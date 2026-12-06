import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct ClaudeHookConfigurationTests {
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

    // MARK: Command

    @Test func commandNeverBlocksFailsOrPrints() {
        #expect(ClaudeHookConfiguration.command(socketPath: socketPath) == """
            /usr/bin/nc -U -w 1 "/Users/me/App Support/CoolNotch/claude-hooks.sock" >/dev/null 2>&1 || true
            """)
    }

    @Test func answerCommandWaitsAndPrintsOnlyTheAnswer() {
        #expect(ClaudeHookConfiguration.answerCommand(socketPath: socketPath) == """
            /usr/bin/nc -U -w 300 "/Users/me/App Support/CoolNotch/claude-hooks.sock" 2>/dev/null || true
            """)
    }

    @Test func commandEscapesShellCharactersInThePath() {
        let command = ClaudeHookConfiguration.command(socketPath: #"/Users/a"b$c`d\e/CoolNotch/claude-hooks.sock"#)

        #expect(command.contains(#""/Users/a\"b\$c\`d\\e/CoolNotch/claude-hooks.sock""#))
    }

    // MARK: Install

    @Test func installingIntoAMissingFileCreatesOnlyTheHooks() throws {
        let settings = try ClaudeHookConfiguration.installing(socketPath: socketPath, into: nil)

        #expect(settings.members?.map(\.key) == ["hooks"])
        #expect(settings["hooks"]?.members?.map(\.key) == ClaudeHookConfiguration.subscriptions.map(\.event))
        #expect(ownHandlerCount(in: settings) == ClaudeHookConfiguration.subscriptions.count)
        #expect(ClaudeHookConfiguration.state(of: settings, socketPath: socketPath) == .installed)
    }

    @Test func installedGroupHasTheDocumentedShape() throws {
        let settings = try ClaudeHookConfiguration.installing(socketPath: socketPath, into: nil)

        let expectedHandler = OrderedJSON.object([
            .init(key: "type", value: .string("command")),
            .init(key: "command", value: .string(ClaudeHookConfiguration.command(socketPath: socketPath))),
            .init(key: "timeout", value: .number("5"))
        ])
        #expect(settings["hooks"]?["Stop"] == .array([
            .object([.init(key: "hooks", value: .array([expectedHandler]))])
        ]))
        #expect(settings["hooks"]?["Notification"]?.elements?.first?["matcher"]
            == .string("permission_prompt|idle_prompt|elicitation_dialog|agent_needs_input"))
    }

    @Test func onlyThePermissionRequestWaitsForAnAnswer() throws {
        let settings = try ClaudeHookConfiguration.installing(socketPath: socketPath, into: nil)
        let answer = ClaudeHookConfiguration.answerCommand(socketPath: socketPath)

        let waiting = ClaudeHookConfiguration.subscriptions.map(\.event).filter { event in
            settings["hooks"]?[event]?.elements?.first?["hooks"]?.elements?.first?["command"] == .string(answer)
        }
        let handler = settings["hooks"]?["PermissionRequest"]?.elements?.first?["hooks"]?.elements?.first

        #expect(waiting == ["PermissionRequest"])
        // The hook's own limit has to outlast the wait, or Claude Code would end it mid-answer.
        #expect(handler?["timeout"] == .number("310"))
    }

    @Test func subagentsAndFailedToolsAreReported() {
        let events = ClaudeHookConfiguration.subscriptions.map(\.event)

        #expect(events.contains("SubagentStart"))
        #expect(events.contains("SubagentStop"))
        #expect(events.contains("PostToolUseFailure"))
    }

    @Test func installingKeepsEveryExistingKeyAndHookInPlace() throws {
        let original = try parse(existingSettings)

        let settings = try ClaudeHookConfiguration.installing(socketPath: socketPath, into: original)

        #expect(settings.members?.map(\.key) == ["model", "permissions", "cleanupPeriodDays", "hooks", "env"])
        #expect(settings["model"] == original["model"])
        #expect(settings["permissions"] == original["permissions"])
        #expect(settings["cleanupPeriodDays"] == .number("0.5"))
        #expect(settings["env"] == original["env"])
        let preToolUse = try #require(settings["hooks"]?["PreToolUse"]?.elements)
        #expect(preToolUse.count == 2)
        #expect(preToolUse.first == original["hooks"]?["PreToolUse"]?.elements?.first)
        #expect(settings["hooks"]?["PostCompact"] == .array([]))
        #expect(settings["hooks"]?.members?.prefix(2).map(\.key) == ["PreToolUse", "PostCompact"])
    }

    @Test func installingTwiceChangesNothing() throws {
        let once = try ClaudeHookConfiguration.installing(socketPath: socketPath, into: try parse(existingSettings))

        let twice = try ClaudeHookConfiguration.installing(socketPath: socketPath, into: once)

        #expect(twice == once)
        #expect(twice.prettyPrinted() == once.prettyPrinted())
    }

    @Test func installingOverAnOlderCommandReplacesItInsteadOfAddingASecond() throws {
        let old = try ClaudeHookConfiguration.installing(
            socketPath: "/old/CoolNotch/claude-hooks.sock", into: try parse(existingSettings)
        )
        #expect(ClaudeHookConfiguration.state(of: old, socketPath: socketPath) == .outdated)

        let updated = try ClaudeHookConfiguration.installing(socketPath: socketPath, into: old)

        #expect(ownHandlerCount(in: updated) == ClaudeHookConfiguration.subscriptions.count)
        #expect(!updated.prettyPrinted().contains("/old/"))
        #expect(ClaudeHookConfiguration.state(of: updated, socketPath: socketPath) == .installed)
    }

    @Test func installingRefusesSettingsItDoesNotUnderstand() throws {
        #expect(throws: ClaudeHookConfigurationError.unexpectedShape("settings")) {
            try ClaudeHookConfiguration.installing(socketPath: socketPath, into: .array([]))
        }
        #expect(throws: ClaudeHookConfigurationError.unexpectedShape("hooks")) {
            try ClaudeHookConfiguration.installing(socketPath: socketPath, into: try parse(#"{"hooks":[]}"#))
        }
        #expect(throws: ClaudeHookConfigurationError.unexpectedShape("hooks.Stop")) {
            try ClaudeHookConfiguration.installing(socketPath: socketPath, into: try parse(#"{"hooks":{"Stop":{}}}"#))
        }
    }
}
