import Foundation
import Observation
import OSLog

struct TrayItem: Codable, Identifiable, Equatable {
    let id: UUID
    /// A bookmark instead of a path, so a file that is moved or renamed is still found; no file data is kept.
    let bookmark: Data
    let displayName: String
    let addedAt: Date
    /// Shared by everything that arrived in one drop, so those items stack. Trays saved before stacking
    /// existed have none.
    var dropID: UUID?
}

/// Where a tray item's file is right now.
enum TrayItemLocation: Equatable {
    case available(URL)
    /// Deleted or moved to the Trash since it was added.
    case missing

    var fileURL: URL? {
        if case .available(let url) = self { return url }
        return nil
    }

    /// A bookmark keeps resolving after the file is trashed; for the tray that file is gone.
    static func isInTrash(_ fileURL: URL) -> Bool {
        fileURL.pathComponents.contains { $0 == ".Trash" || $0 == ".Trashes" }
    }
}

/// The temporary file shelf. Persisted as JSON so the tray survives relaunches.
@Observable
final class TrayStore {
    private(set) var items: [TrayItem]

    @ObservationIgnored var itemCountDidChange: ((Int) -> Void)?
    @ObservationIgnored private let document: LocalDocument<[TrayItem]>
    /// Holds the files CoolNotch wrote itself (dropped images, links, text). Only those are ever deleted.
    @ObservationIgnored private let ownedFolder: DroppedFileFolder

    init(document: LocalDocument<[TrayItem]>, ownedFolder: DroppedFileFolder = .tray) {
        self.document = document
        self.ownedFolder = ownedFolder
        items = document.load(default: [])
    }

    /// Files already in the tray are skipped. `dropID` is the same for every file of one drop.
    func add(_ urls: [URL], dropID: UUID) {
        let existingURLs = Set(items.compactMap { location(of: $0).fileURL?.standardizedFileURL })
        let newItems = urls
            .filter { !existingURLs.contains($0.standardizedFileURL) }
            .compactMap { Self.makeItem(for: $0, dropID: dropID) }
        guard !newItems.isEmpty else { return }
        items.append(contentsOf: newItems)
        itemsDidChange()
    }

    func remove(_ ids: Set<TrayItem.ID>) {
        items.filter { ids.contains($0.id) }.forEach(deleteOwnedCopy)
        items.removeAll { ids.contains($0.id) }
        itemsDidChange()
    }

    func removeAll() {
        items.removeAll()
        do {
            try ownedFolder.deleteEverything()
        } catch {
            Logger.persistence.error("Could not empty the tray folder: \(error.localizedDescription, privacy: .public)")
        }
        itemsDidChange()
    }

    func flushPendingSave() {
        document.flush()
    }

    func location(of item: TrayItem) -> TrayItemLocation {
        var isStale = false
        do {
            let fileURL = try URL(
                resolvingBookmarkData: item.bookmark, options: [.withoutUI], bookmarkDataIsStale: &isStale
            )
            return TrayItemLocation.isInTrash(fileURL) ? .missing : .available(fileURL)
        } catch {
            Logger.persistence.info("Tray item no longer resolves: \(item.displayName, privacy: .public)")
            return .missing
        }
    }

    /// True for content CoolNotch wrote itself; false for a file that is only referenced where the user keeps it.
    func isOwnedCopy(_ fileURL: URL) -> Bool {
        ownedFolder.owns(fileURL)
    }

    private func deleteOwnedCopy(of item: TrayItem) {
        guard let fileURL = location(of: item).fileURL else { return }
        do {
            try ownedFolder.delete(fileURL)
        } catch {
            let name = item.displayName
            Logger.persistence.error(
                "Could not delete \(name, privacy: .public): \(error.localizedDescription, privacy: .public)"
            )
        }
    }

    private func itemsDidChange() {
        document.scheduleSave(items)
        itemCountDidChange?(items.count)
    }

    private static func makeItem(for url: URL, dropID: UUID) -> TrayItem? {
        do {
            let bookmark = try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
            return TrayItem(
                id: UUID(), bookmark: bookmark, displayName: url.lastPathComponent, addedAt: Date(), dropID: dropID
            )
        } catch {
            let fileName = url.lastPathComponent
            Logger.persistence.error(
                "Could not bookmark \(fileName, privacy: .public): \(error.localizedDescription, privacy: .public)"
            )
            return nil
        }
    }
}
