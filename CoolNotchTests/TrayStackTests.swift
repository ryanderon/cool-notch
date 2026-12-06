import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct TrayStackTests {
    private let photoDrop = UUID()

    private func item(_ name: String, dropID: UUID? = nil) -> TrayItem {
        TrayItem(id: UUID(), bookmark: Data(), displayName: name, addedAt: .distantPast, dropID: dropID)
    }

    @Test func itemsOfOneDropStackTogether() {
        let items = [item("a.jpg", dropID: photoDrop), item("b.jpg", dropID: photoDrop), item("notes.txt")]

        let stacks = TrayStack.stacks(of: items)

        #expect(stacks.map { $0.items.map(\.displayName) } == [["a.jpg", "b.jpg"], ["notes.txt"]])
        #expect(stacks.map(\.isStacked) == [true, false])
        #expect(stacks.first?.id == photoDrop)
    }

    @Test func aStackSitsWhereItsFirstItemWasDropped() {
        let items = [item("a.jpg", dropID: photoDrop), item("solo.pdf"), item("b.jpg", dropID: photoDrop)]

        #expect(TrayStack.stacks(of: items).map { $0.items.map(\.displayName) } == [["a.jpg", "b.jpg"], ["solo.pdf"]])
    }

    @Test func itemsSavedBeforeStackingExistedStaySingle() {
        let stacks = TrayStack.stacks(of: [item("old-1.txt"), item("old-2.txt")])

        #expect(stacks.count == 2)
        #expect(stacks.allSatisfy { !$0.isStacked })
    }

    @Test func collapsedStackIsOneEntry() {
        let items = [item("a.jpg", dropID: photoDrop), item("b.jpg", dropID: photoDrop), item("solo.pdf")]

        let entries = TrayShelfEntry.entries(for: items, expandedStackIDs: [])

        #expect(entries.count == 2)
        #expect(entries.first?.id == .stack(photoDrop))
        #expect(entries.last == .item(items[2]))
    }

    @Test func expandedStackShowsAHandleThenEachItem() {
        let items = [item("a.jpg", dropID: photoDrop), item("b.jpg", dropID: photoDrop)]

        let entries = TrayShelfEntry.entries(for: items, expandedStackIDs: [photoDrop])

        #expect(entries.map(\.id) == [.handle(photoDrop), .item(items[0].id), .item(items[1].id)])
        #expect(entries.last == .stackedItem(items[1]))
    }

    @Test func aStackDownToOneItemIsAPlainItemEvenIfItWasExpanded() {
        let items = [item("a.jpg", dropID: photoDrop)]

        #expect(TrayShelfEntry.entries(for: items, expandedStackIDs: [photoDrop]) == [.item(items[0])])
    }

    @Test func trashedFilesCountAsMissing() {
        #expect(TrayItemLocation.isInTrash(URL(filePath: "/Users/someone/.Trash/Report.pdf")))
        #expect(TrayItemLocation.isInTrash(URL(filePath: "/Volumes/Backup/.Trashes/501/Report.pdf")))
        #expect(!TrayItemLocation.isInTrash(URL(filePath: "/Users/someone/Desktop/Trash/Report.pdf")))
    }
}

@MainActor
struct TrayStoreTests {
    private let root = FileManager.default.temporaryDirectory
        .appending(path: "CoolNotchTests-tray-\(UUID().uuidString)", directoryHint: .isDirectory)

    private var ownedFolder: DroppedFileFolder {
        DroppedFileFolder(directory: root.appending(path: "TrayDrops", directoryHint: .isDirectory))
    }

    private func makeStore() -> TrayStore {
        let document = LocalDocument<[TrayItem]>(store: JSONFileStore(fileURL: root.appending(path: "tray.json")))
        return TrayStore(document: document, ownedFolder: ownedFolder)
    }

    /// Stands in for a file the user dragged from Finder: it lives outside the folder CoolNotch owns.
    private func makeUserFile(named name: String) throws -> URL {
        let folder = root.appending(path: "Desktop", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let fileURL = folder.appending(path: name)
        try Data(name.utf8).write(to: fileURL)
        return fileURL
    }

    private func exists(_ fileURL: URL) -> Bool {
        FileManager.default.fileExists(atPath: fileURL.path(percentEncoded: false))
    }

    @Test func oneDropSharesOneDropID() throws {
        let store = makeStore()
        let dropID = UUID()

        store.add([try makeUserFile(named: "a.txt"), try makeUserFile(named: "b.txt")], dropID: dropID)

        #expect(store.items.map(\.displayName) == ["a.txt", "b.txt"])
        #expect(store.items.allSatisfy { $0.dropID == dropID })
        try FileManager.default.removeItem(at: root)
    }

    @Test func aFileAlreadyInTheTrayIsNotAddedTwice() throws {
        let store = makeStore()
        let fileURL = try makeUserFile(named: "a.txt")

        store.add([fileURL], dropID: UUID())
        store.add([fileURL], dropID: UUID())

        #expect(store.items.count == 1)
        try FileManager.default.removeItem(at: root)
    }

    @Test func removingAnItemDeletesContentCoolNotchWroteButNeverTheUsersFile() throws {
        let store = makeStore()
        let userFile = try makeUserFile(named: "keep.txt")
        let ownedCopy = try ownedFolder.write(.text("dropped text"))
        store.add([userFile, ownedCopy], dropID: UUID())

        store.remove(Set(store.items.map(\.id)))

        #expect(store.items.isEmpty)
        #expect(exists(userFile))
        #expect(!exists(ownedCopy))
        try FileManager.default.removeItem(at: root)
    }

    @Test func clearingTheTrayEmptiesTheOwnedFolderOnly() throws {
        let store = makeStore()
        let userFile = try makeUserFile(named: "keep.txt")
        let ownedCopy = try ownedFolder.write(.text("dropped text"))
        store.add([userFile, ownedCopy], dropID: UUID())

        store.removeAll()

        #expect(store.items.isEmpty)
        #expect(exists(userFile))
        #expect(!exists(ownedCopy))
        try FileManager.default.removeItem(at: root)
    }

    @Test func aDeletedFileIsReportedMissing() throws {
        let store = makeStore()
        let fileURL = try makeUserFile(named: "gone.txt")
        store.add([fileURL], dropID: UUID())
        let item = try #require(store.items.first)
        #expect(store.location(of: item).fileURL != nil)

        try FileManager.default.removeItem(at: fileURL)

        #expect(store.location(of: item) == .missing)
        try FileManager.default.removeItem(at: root)
    }

    @Test func traysSavedBeforeStackingExistedStillLoad() throws {
        let legacyJSON = """
            [{"id": "6F9619FF-8B86-D011-B42D-00C04FC964FF", "bookmark": "", "displayName": "old.txt",
              "addedAt": "2025-09-30T08:00:00Z"}]
            """
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try Data(legacyJSON.utf8).write(to: root.appending(path: "tray.json"))

        let store = makeStore()

        #expect(store.items.map(\.displayName) == ["old.txt"])
        #expect(store.items.first?.dropID == nil)
        try FileManager.default.removeItem(at: root)
    }

    @Test func dropIDSurvivesARelaunch() throws {
        let dropID = UUID()
        let store = makeStore()
        store.add([try makeUserFile(named: "a.txt")], dropID: dropID)
        store.flushPendingSave()

        #expect(makeStore().items.first?.dropID == dropID)
        try FileManager.default.removeItem(at: root)
    }

    @Test func newShelfSettingsAreOffByDefaultAndPersist() throws {
        let defaults = try makeIsolatedDefaults()
        let shelf = ShelfSettings(defaults: defaults)
        #expect(!shelf.dropsStraightIntoTray && !shelf.opensTrayWhenFilled && !shelf.remembersLastTab)

        shelf.dropsStraightIntoTray = true
        shelf.opensTrayWhenFilled = true
        shelf.remembersLastTab = true

        let reloaded = ShelfSettings(defaults: defaults)
        #expect(reloaded.dropsStraightIntoTray && reloaded.opensTrayWhenFilled && reloaded.remembersLastTab)
        reloaded.resetToDefaults()
        #expect(!reloaded.dropsStraightIntoTray && !reloaded.opensTrayWhenFilled && !reloaded.remembersLastTab)
    }
}
