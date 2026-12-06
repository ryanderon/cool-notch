import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct ClipboardHistoryTests {
    private let date = Date(timeIntervalSince1970: 3_000_000)

    @Test func newestCopyComesFirst() {
        var history = ClipboardHistory()
        history.record(.text("one"), at: date)
        history.record(.text("two"), at: date)
        #expect(history.items.map(\.content) == [.text("two"), .text("one")])
    }

    @Test func copyingAgainMovesToTheTopWithoutDuplicating() {
        var history = ClipboardHistory()
        history.record(.text("one"), at: date)
        history.record(.text("two"), at: date)
        history.record(.text("one"), at: date)
        #expect(history.items.map(\.content) == [.text("one"), .text("two")])
    }

    @Test func historyKeepsOnlyTheLatestCopies() {
        var history = ClipboardHistory()
        for index in 0..<(ClipboardHistory.capacity + 5) {
            history.record(.text("\(index)"), at: date)
        }
        #expect(history.items.count == ClipboardHistory.capacity)
        #expect(history.items.first?.content == .text("\(ClipboardHistory.capacity + 4)"))
    }

    @Test func blankAndHugeCopiesAreSkipped() {
        var history = ClipboardHistory()
        history.record(.text("  \n "), at: date)
        history.record(.image(Data(count: ClipboardHistory.maximumContentBytes + 1)), at: date)
        #expect(history.items.isEmpty)
    }
}
