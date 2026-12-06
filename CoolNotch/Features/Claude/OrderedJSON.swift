import Foundation

/// A JSON document that remembers the order of object keys and the exact spelling of numbers.
/// `~/.claude/settings.json` is the user's own file: editing it through `JSONSerialization` would shuffle
/// every key and rewrite `0.1` as `0.10000000000000001`, so the hook installer edits this tree instead.
nonisolated indirect enum OrderedJSON: Equatable, Sendable {
    struct Member: Equatable, Sendable {
        let key: String
        var value: OrderedJSON
    }

    case object([Member])
    case array([OrderedJSON])
    case string(String)
    /// The literal as written in the source, never converted to a floating-point value.
    case number(String)
    case bool(Bool)
    case null

    var members: [Member]? {
        if case .object(let members) = self { return members }
        return nil
    }

    var elements: [OrderedJSON]? {
        if case .array(let elements) = self { return elements }
        return nil
    }

    var text: String? {
        if case .string(let text) = self { return text }
        return nil
    }

    subscript(key: String) -> OrderedJSON? {
        members?.first { $0.key == key }?.value
    }

    /// Replaces the value of `key` in place, or appends the key at the end; `nil` removes it.
    /// Anything that is not an object is returned unchanged.
    func setting(_ key: String, to value: OrderedJSON?) -> OrderedJSON {
        guard var members else { return self }
        let index = members.firstIndex { $0.key == key }
        switch (index, value) {
        case (let index?, let value?): members[index].value = value
        case (let index?, nil): members.remove(at: index)
        case (nil, let value?): members.append(Member(key: key, value: value))
        case (nil, nil): break
        }
        return .object(members)
    }
}

nonisolated extension OrderedJSON {
    /// Two-space indentation and a trailing newline, the shape Claude Code itself writes.
    func prettyPrinted() -> String {
        rendered(indent: "") + "\n"
    }

    private func rendered(indent: String) -> String {
        let inner = indent + "  "
        switch self {
        case .object(let members):
            let lines = members.map { Self.quoted($0.key) + ": " + $0.value.rendered(indent: inner) }
            return Self.block(lines, brackets: ("{", "}"), indent: indent)
        case .array(let elements):
            return Self.block(elements.map { $0.rendered(indent: inner) }, brackets: ("[", "]"), indent: indent)
        case .string(let text): return Self.quoted(text)
        case .number(let literal): return literal
        case .bool(let flag): return flag ? "true" : "false"
        case .null: return "null"
        }
    }

    private static func block(_ lines: [String], brackets: (open: String, close: String), indent: String) -> String {
        guard !lines.isEmpty else { return brackets.open + brackets.close }
        let body = lines.map { indent + "  " + $0 }.joined(separator: ",\n")
        return brackets.open + "\n" + body + "\n" + indent + brackets.close
    }

    private static let escapes: [Unicode.Scalar: String] = [
        "\"": "\\\"", "\\": "\\\\", "\n": "\\n", "\r": "\\r", "\t": "\\t"
    ]

    private static func quoted(_ text: String) -> String {
        var quoted = "\""
        for scalar in text.unicodeScalars {
            if let escape = escapes[scalar] {
                quoted.append(escape)
            } else if scalar.value < 0x20 {
                quoted.append(String(format: "\\u%04x", scalar.value))
            } else {
                quoted.unicodeScalars.append(scalar)
            }
        }
        return quoted + "\""
    }
}
