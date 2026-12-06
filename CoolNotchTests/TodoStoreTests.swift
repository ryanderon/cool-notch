import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct TodoStoreTests {
    private let fileURL = FileManager.default.temporaryDirectory
        .appending(path: "CoolNotchTests-todos-\(UUID().uuidString).json")

    private func makeStore() -> TodoStore {
        TodoStore(document: LocalDocument(store: JSONFileStore(fileURL: fileURL)))
    }

    private func item(_ title: String, isDone: Bool = false, isFavorite: Bool = false) -> TodoItem {
        TodoItem(id: UUID(), title: title, isDone: isDone, isFavorite: isFavorite)
    }

    @Test func favoritesComeFirstAndCompletedTasksSinkToTheBottom() {
        let items = [
            item("plain"),
            item("done", isDone: true),
            item("starred", isFavorite: true),
            item("done and starred", isDone: true, isFavorite: true)
        ]

        #expect(items.inDisplayOrder.map(\.title) == ["starred", "plain", "done and starred", "done"])
    }

    @Test func tasksOfTheSameRankKeepTheOrderTheyWereAddedIn() {
        let items = [item("first"), item("second"), item("third", isFavorite: true), item("fourth", isFavorite: true)]

        #expect(items.inDisplayOrder.map(\.title) == ["third", "fourth", "first", "second"])
    }

    @Test func filesSavedBeforeFavoritesExistedDecodeAsNotFavorited() throws {
        let legacyJSON = """
            [
              {"id": "6F9619FF-8B86-D011-B42D-00C04FC964FF", "title": "Buy film", "isDone": true},
              {"id": "7F9619FF-8B86-D011-B42D-00C04FC964FF", "title": "Rewind tape", "isDone": false}
            ]
            """
        try Data(legacyJSON.utf8).write(to: fileURL)

        let store = makeStore()

        #expect(store.items.map(\.title) == ["Buy film", "Rewind tape"])
        #expect(store.items.map(\.isDone) == [true, false])
        #expect(store.items.allSatisfy { !$0.isFavorite })
        try FileManager.default.removeItem(at: fileURL)
    }

    @Test func favoriteSurvivesSavingAndLoading() throws {
        let store = makeStore()
        store.add(title: "Water the plants")
        let id = try #require(store.items.first?.id)

        store.toggleFavorite(id)
        store.flushPendingSave()

        #expect(makeStore().items.first?.isFavorite == true)
        try FileManager.default.removeItem(at: fileURL)
    }

    @Test func openCountLeavesOutCompletedTasks() throws {
        let store = makeStore()
        store.add(title: "one")
        store.add(title: "two")
        store.add(title: "three")
        let first = try #require(store.items.first?.id)

        store.toggle(first)

        #expect(store.openCount == 2)
        store.clearCompleted()
        #expect(store.openCount == 2)
        #expect(store.items.count == 2)
    }

    @Test func togglingFavoriteTwiceRestoresTheOriginalOrder() throws {
        let store = makeStore()
        store.add(title: "one")
        store.add(title: "two")
        let second = try #require(store.items.last?.id)

        store.toggleFavorite(second)
        #expect(store.items.inDisplayOrder.map(\.title) == ["two", "one"])

        store.toggleFavorite(second)
        #expect(store.items.inDisplayOrder.map(\.title) == ["one", "two"])
        #expect(!store.hasCompletedItems)
    }
}
