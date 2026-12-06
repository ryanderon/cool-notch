import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct ClaudeOrderedJSONTests {
    private func parse(_ text: String) throws -> OrderedJSON {
        try OrderedJSON(parsing: Data(text.utf8))
    }

    @Test func parsesEveryKindOfValue() throws {
        let json = try parse(#" { "a" : "x", "b": [1, -2.50, 1e5], "c": true, "d": false, "e": null, "f": {} } "#)

        #expect(json == .object([
            .init(key: "a", value: .string("x")),
            .init(key: "b", value: .array([.number("1"), .number("-2.50"), .number("1e5")])),
            .init(key: "c", value: .bool(true)),
            .init(key: "d", value: .bool(false)),
            .init(key: "e", value: .null),
            .init(key: "f", value: .object([]))
        ]))
    }

    @Test func keepsKeyOrderAndDuplicateKeys() throws {
        let json = try parse(#"{"zebra":1,"apple":2,"zebra":3}"#)

        #expect(json.members?.map(\.key) == ["zebra", "apple", "zebra"])
    }

    @Test func decodesStringEscapes() throws {
        let json = try parse(#"["a\"b\\c\/d\n\t", "caf\u00e9", "\ud83d\ude00", "naïve"]"#)

        let expected = ["a\"b\\c/d\n\t", "caf\u{E9}", "\u{1F600}", "naïve"]

        #expect(json == .array(expected.map(OrderedJSON.string)))
    }

    @Test(arguments: [
        "", "{", #"{"a":1,}"#, "[1,]", #"{"a" 1}"#, #"{a:1}"#, "// comment\n{}", "{} {}", #""unterminated"#,
        #""bad \x escape""#, #""\ud83d alone""#, "01x", "-", "1.", "+1", "tru", "nul"
    ])
    func rejectsInvalidDocuments(text: String) {
        #expect(throws: OrderedJSONError.self) {
            try parse(text)
        }
    }

    @Test func rejectsDocumentsNestedBeyondTheLimit() {
        let text = String(repeating: "[", count: 200) + String(repeating: "]", count: 200)

        #expect(throws: OrderedJSONError.nestedTooDeep) {
            try parse(text)
        }
    }

    @Test func prettyPrintsWithTwoSpacesAndATrailingNewline() throws {
        let json = try parse(#"{"model":"opus","list":[1,{"k":null}],"empty":{},"none":[]}"#)

        #expect(json.prettyPrinted() == """
            {
              "model": "opus",
              "list": [
                1,
                {
                  "k": null
                }
              ],
              "empty": {},
              "none": []
            }

            """)
    }

    @Test func printedDocumentParsesBackToTheSameValue() throws {
        let json = OrderedJSON.object([
            .init(key: "quote\"and\\slash", value: .string("line\nbreak\ttab \u{01} bell / café \u{1F600}")),
            .init(key: "n", value: .number("0.1"))
        ])

        #expect(try parse(json.prettyPrinted()) == json)
        #expect(json.prettyPrinted().contains(#""n": 0.1"#))
        #expect(json.prettyPrinted().contains(#"\u0001"#))
    }

    @Test func settingReplacesInPlaceAppendsOrRemoves() throws {
        let json = try parse(#"{"a":1,"b":2}"#)

        #expect(json.setting("a", to: .null) == (try parse(#"{"a":null,"b":2}"#)))
        #expect(json.setting("c", to: .bool(true)) == (try parse(#"{"a":1,"b":2,"c":true}"#)))
        #expect(json.setting("a", to: nil) == (try parse(#"{"b":2}"#)))
        #expect(json.setting("missing", to: nil) == json)
        #expect(OrderedJSON.array([]).setting("a", to: .null) == .array([]))
    }
}
