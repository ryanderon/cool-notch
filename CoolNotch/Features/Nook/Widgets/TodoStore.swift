import Foundation
import Observation

struct TodoItem: Codable, Identifiable, Equatable {
    let id: UUID
    var title: String
    var isDone: Bool
    var isFavorite = false
}

extension TodoItem {
    private enum CodingKeys: String, CodingKey {
        case id
        case title
        case isDone
        case isFavorite
    }

    /// Files saved before favorites existed have no `isFavorite` key; those tasks load as not favorited.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        isDone = try container.decode(Bool.self, forKey: .isDone)
        isFavorite = try container.decodeIfPresent(Bool.self, forKey: .isFavorite) ?? false
    }

    /// Open tasks come before completed ones, and favorites lead their group.
    fileprivate var displayRank: Int {
        (isDone ? 2 : 0) + (isFavorite ? 0 : 1)
    }
}

extension [TodoItem] {
    /// The order the widget lists tasks in. Tasks of the same rank keep the order they were added in,
    /// so starring or completing one never shuffles the others.
    var inDisplayOrder: [TodoItem] {
        enumerated()
            .sorted { first, second in
                let ranks = (first.element.displayRank, second.element.displayRank)
                return ranks.0 == ranks.1 ? first.offset < second.offset : ranks.0 < ranks.1
            }
            .map(\.element)
    }
}

/// Local-only to-dos, stored as JSON in Application Support.
@Observable
final class TodoStore {
    private(set) var items: [TodoItem]

    @ObservationIgnored private let document: LocalDocument<[TodoItem]>

    init(document: LocalDocument<[TodoItem]>) {
        self.document = document
        items = document.load(default: [])
    }

    var hasCompletedItems: Bool { items.contains(where: \.isDone) }
    /// Tasks still to do: the number beside the widget's title.
    var openCount: Int { items.count { !$0.isDone } }

    func add(title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        items.append(TodoItem(id: UUID(), title: trimmed, isDone: false))
        document.scheduleSave(items)
    }

    func toggle(_ id: TodoItem.ID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].isDone.toggle()
        document.scheduleSave(items)
    }

    func toggleFavorite(_ id: TodoItem.ID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].isFavorite.toggle()
        document.scheduleSave(items)
    }

    func delete(_ id: TodoItem.ID) {
        items.removeAll { $0.id == id }
        document.scheduleSave(items)
    }

    func flushPendingSave() {
        document.flush()
    }

    func clearCompleted() {
        items.removeAll(where: \.isDone)
        document.scheduleSave(items)
    }
}
