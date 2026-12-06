import Foundation
import Observation

/// One thing that was copied. Images keep their PNG data so they can be copied back.
struct ClipboardItem: Identifiable, Equatable {
    enum Content: Equatable {
        case text(String)
        case link(URL)
        case image(Data)
    }

    let id: UUID
    let content: Content
    let copiedAt: Date
}

/// The most recent copies, newest first. Copying something already in the list moves it to the top instead
/// of adding a duplicate. Pure, so the rules are tested without a pasteboard.
struct ClipboardHistory: Equatable {
    static let capacity = 20
    /// Very large text or images are skipped rather than kept in memory.
    static let maximumContentBytes = 5_000_000

    private(set) var items: [ClipboardItem] = []

    mutating func record(_ content: ClipboardItem.Content, at date: Date) {
        guard Self.byteCount(of: content) <= Self.maximumContentBytes, !Self.isBlank(content) else { return }
        items.removeAll { $0.content == content }
        items.insert(ClipboardItem(id: UUID(), content: content, copiedAt: date), at: 0)
        if items.count > Self.capacity {
            items.removeLast(items.count - Self.capacity)
        }
    }

    mutating func remove(_ id: ClipboardItem.ID) {
        items.removeAll { $0.id == id }
    }

    mutating func removeAll() {
        items = []
    }

    private static func byteCount(of content: ClipboardItem.Content) -> Int {
        switch content {
        case .text(let text): text.utf8.count
        case .link(let url): url.absoluteString.utf8.count
        case .image(let data): data.count
        }
    }

    private static func isBlank(_ content: ClipboardItem.Content) -> Bool {
        if case .text(let text) = content {
            return text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        return false
    }
}

/// Clipboard history for the nook widget. Kept in memory only: copied passwords or messages never touch disk,
/// and the history is gone when CoolNotch quits or the widget is turned off.
@Observable
final class ClipboardStore {
    private(set) var history = ClipboardHistory()

    func record(_ content: ClipboardItem.Content) {
        history.record(content, at: Date())
    }

    func remove(_ id: ClipboardItem.ID) {
        history.remove(id)
    }

    func removeAll() {
        history.removeAll()
    }
}
