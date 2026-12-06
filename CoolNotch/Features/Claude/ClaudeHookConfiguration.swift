import Foundation

nonisolated enum ClaudeHookConfigurationError: Error, Equatable {
    /// The settings file is valid JSON, but the named part is not shaped the way Claude Code documents it.
    case unexpectedShape(String)
}

/// The edit CoolNotch makes to `~/.claude/settings.json`, as pure functions over the parsed document.
/// Schema (code.claude.com/docs/en/hooks): `hooks` maps an event name to an array of matcher groups, and each
/// group holds a `hooks` array of handlers such as `{"type": "command", "command": "...", "timeout": 5}`.
nonisolated enum ClaudeHookConfiguration {
    enum State: Equatable {
        case installed
        /// Some CoolNotch handlers are present, but not the set this version installs.
        case outdated
        case notInstalled
    }

    struct Subscription: Equatable {
        let event: String
        /// Events that take a matcher only fire the command for these values; nil matches everything.
        let matcher: String?
    }

    static let subscriptions = [
        Subscription(event: "SessionStart", matcher: nil),
        Subscription(event: "UserPromptSubmit", matcher: nil),
        Subscription(event: "PreToolUse", matcher: nil),
        Subscription(event: "PostToolUse", matcher: nil),
        Subscription(event: "PostToolUseFailure", matcher: nil),
        Subscription(event: answeredEvent, matcher: nil),
        Subscription(event: "Notification", matcher: trackedNotificationTypes),
        Subscription(event: "SubagentStart", matcher: nil),
        Subscription(event: "SubagentStop", matcher: nil),
        Subscription(event: "Stop", matcher: nil),
        Subscription(event: "StopFailure", matcher: nil),
        Subscription(event: "SessionEnd", matcher: nil)
    ]

    /// For `Notification` the matcher is compared with `notification_type`; `|` separates exact values.
    private static let trackedNotificationTypes = "permission_prompt|idle_prompt|elicitation_dialog|agent_needs_input"

    /// Every handler CoolNotch ever installs talks to this socket, which is how its handlers are recognised
    /// later without touching anyone else's.
    static let socketMarker = "\(AppIdentity.folderName)/claude-hooks.sock"

    /// The one event whose command waits for CoolNotch's answer and prints it for Claude Code.
    static let answeredEvent = "PermissionRequest"

    /// How long `nc` keeps a permission request open with nothing arriving. CoolNotch lets the request go
    /// much sooner (the "Answer within" setting); this only bounds a CoolNotch that has stopped responding.
    static let answerWaitSeconds = 300

    /// Hooks run in order and Claude Code waits for each one, so the command must return at once: `nc` gives up
    /// after one idle second, a missing socket fails immediately, and `|| true` turns every failure into
    /// success. Nothing may reach stdout, because Claude Code adds a hook's stdout to the conversation for
    /// some events.
    static func command(socketPath: String) -> String {
        "/usr/bin/nc -U -w 1 \"\(shellEscaped(socketPath))\" >/dev/null 2>&1 || true"
    }

    /// The command for `answeredEvent`: `nc` sends the request, then prints whatever CoolNotch writes back,
    /// which is the decision Claude Code reads from the hook's stdout. With no answer it prints nothing and
    /// Claude Code asks in the terminal as usual.
    static func answerCommand(socketPath: String) -> String {
        "/usr/bin/nc -U -w \(answerWaitSeconds) \"\(shellEscaped(socketPath))\" 2>/dev/null || true"
    }

    private static func shellEscaped(_ path: String) -> String {
        path.reduce(into: "") { escaped, character in
            if "\\\"$`".contains(character) { escaped.append("\\") }
            escaped.append(character)
        }
    }

    static func state(of settings: OrderedJSON?, socketPath: String) -> State {
        let installed = ownGroups(in: settings).sorted { $0.event < $1.event }
        if installed.isEmpty { return .notInstalled }
        let expected = subscriptions
            .map { OwnGroup(event: $0.event, group: group(for: $0, socketPath: socketPath)) }
            .sorted { $0.event < $1.event }
        return installed == expected ? .installed : .outdated
    }

    /// Adds CoolNotch's handlers after whatever is already there. Installing twice changes nothing.
    static func installing(socketPath: String, into settings: OrderedJSON?) throws -> OrderedJSON {
        let root = settings ?? .object([])
        guard root.members != nil else { throw ClaudeHookConfigurationError.unexpectedShape("settings") }
        if state(of: root, socketPath: socketPath) == .installed { return root }
        let cleaned = try removing(from: root)
        var hooks = cleaned["hooks"] ?? .object([])
        for subscription in subscriptions {
            let groups = try existingGroups(for: subscription.event, in: hooks)
            let own = group(for: subscription, socketPath: socketPath)
            hooks = hooks.setting(subscription.event, to: .array(groups + [own]))
        }
        return cleaned.setting("hooks", to: hooks)
    }

    private static func existingGroups(for event: String, in hooks: OrderedJSON) throws -> [OrderedJSON] {
        guard let existing = hooks[event] else { return [] }
        guard let groups = existing.elements else {
            throw ClaudeHookConfigurationError.unexpectedShape("hooks.\(event)")
        }
        return groups
    }

    /// Removes only CoolNotch's handlers. A group, an event, or the `hooks` key itself disappears only when
    /// removing those handlers is what emptied it.
    static func removing(from settings: OrderedJSON) throws -> OrderedJSON {
        guard let hooks = settings["hooks"] else { return settings }
        guard let events = hooks.members else { throw ClaudeHookConfigurationError.unexpectedShape("hooks") }
        var remaining: [OrderedJSON.Member] = []
        for event in events {
            guard let groups = event.value.elements else {
                remaining.append(event)
                continue
            }
            let kept = groups.compactMap(strippingOwnHandlers)
            if !kept.isEmpty || groups.isEmpty {
                remaining.append(OrderedJSON.Member(key: event.key, value: .array(kept)))
            }
        }
        let isEmptied = remaining.isEmpty && !events.isEmpty
        return settings.setting("hooks", to: isEmptied ? nil : .object(remaining))
    }

    private struct OwnGroup: Equatable {
        let event: String
        let group: OrderedJSON
    }

    private static func ownGroups(in settings: OrderedJSON?) -> [OwnGroup] {
        let events = settings?["hooks"]?.members ?? []
        return events.flatMap { event in
            (event.value.elements ?? [])
                .filter { $0["hooks"]?.elements?.contains(where: isOwnHandler) == true }
                .map { OwnGroup(event: event.key, group: $0) }
        }
    }

    /// Returns nil when the group held nothing but CoolNotch's handlers.
    private static func strippingOwnHandlers(from group: OrderedJSON) -> OrderedJSON? {
        guard let handlers = group["hooks"]?.elements else { return group }
        let kept = handlers.filter { !isOwnHandler($0) }
        if kept.count == handlers.count { return group }
        return kept.isEmpty ? nil : group.setting("hooks", to: .array(kept))
    }

    private static func isOwnHandler(_ handler: OrderedJSON) -> Bool {
        handler["command"]?.text?.contains(socketMarker) == true
    }

    private static func group(for subscription: Subscription, socketPath: String) -> OrderedJSON {
        let awaitsAnswer = subscription.event == answeredEvent
        let handler = OrderedJSON.object([
            OrderedJSON.Member(key: "type", value: .string("command")),
            OrderedJSON.Member(
                key: "command",
                value: .string(awaitsAnswer ? answerCommand(socketPath: socketPath) : command(socketPath: socketPath))
            ),
            // Seconds. A backstop a little above what `nc` allows itself.
            OrderedJSON.Member(key: "timeout", value: .number(awaitsAnswer ? "\(answerWaitSeconds + 10)" : "5"))
        ])
        let matcher = subscription.matcher.map { [OrderedJSON.Member(key: "matcher", value: .string($0))] } ?? []
        return .object(matcher + [OrderedJSON.Member(key: "hooks", value: .array([handler]))])
    }
}
