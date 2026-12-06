import AppKit
import OSLog

/// Everything that puts content into the tray or sends it on: drags over the notch, pastes, and the
/// actions on tray tiles.
extension AppModel {
    var dropAreaMode: DropAreaLayout.Mode {
        settings.shelf.dropsStraightIntoTray ? .trayOnly : .chooser
    }

    // MARK: Drag over the notch

    func dragEntered(carrying content: DroppedContent) {
        drops.begin(with: content)
        coordinator.dragEntered()
    }

    /// `point` is measured from the top-left corner of the notch shape.
    func dragMoved(to point: CGPoint) {
        guard let layout, let content = drops.draggedContent else { return }
        let area = DropAreaLayout(notchLayout: layout, mode: dropAreaMode)
        drops.retarget(area.target(at: point, airDrop: AirDropAvailability(content)))
    }

    func dragEnded() {
        coordinator.dragExited()
        drops.end()
    }

    func acceptDrop(from reader: DroppedContentReader) {
        guard let content = drops.draggedContent else { return }
        switch drops.target {
        case .tray: keepInTray(content, from: reader)
        case .airDrop: sendViaAirDrop(content, from: reader)
        }
    }

    // MARK: Tray

    func pasteIntoTray() {
        let reader = DroppedContentReader.clipboard
        guard let content = DroppedContent(reader.snapshot) else {
            drops.notice = .nothingToPaste
            return
        }
        keepInTray(content, from: reader)
    }

    /// Everything added in one call stacks as one drop.
    func addToTray(_ urls: [URL], dropID: UUID = UUID()) {
        guard !urls.isEmpty else {
            drops.notice = .contentNotKept
            return
        }
        drops.notice = nil
        tray.add(urls, dropID: dropID)
        petCompanion?.store.fileWasDropped()
    }

    /// Content CoolNotch wrote itself is deleted with its item; files referenced on disk are left alone.
    func removeFromTray(_ ids: Set<TrayItem.ID>) {
        tray.remove(ids)
        ids.forEach { trayThumbnails.removeThumbnail(for: $0) }
    }

    func clearTray() {
        tray.items.forEach { trayThumbnails.removeThumbnail(for: $0.id) }
        tray.removeAll()
        drops.notice = nil
    }

    func copyToClipboard(_ fileURLs: [URL]) {
        guard !fileURLs.isEmpty else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.writeObjects(fileURLs.map { $0 as NSURL })
    }

    func revealInFinder(_ fileURLs: [URL]) {
        guard !fileURLs.isEmpty else { return }
        NSWorkspace.shared.activateFileViewerSelecting(fileURLs)
    }

    // MARK: AirDrop

    /// The AirDrop picker belongs to this app, which is never frontmost on its own. When AirDrop can't take
    /// the items, the tray opens with the reason instead of nothing happening.
    func sendViaAirDrop(_ urls: [URL]) {
        let items = urls.map(airDropItem(for:))
        guard !items.isEmpty, let service = NSSharingService(named: .sendViaAirDrop),
              service.canPerform(withItems: items) else {
            drops.notice = .airDropUnavailable
            coordinator.open(.tray)
            return
        }
        NSApplication.shared.activate()
        service.perform(withItems: items)
        petCompanion?.store.fileWasDropped()
    }

    private func keepInTray(_ content: DroppedContent, from reader: DroppedContentReader) {
        let dropID = UUID()
        DropIntake(folder: .tray, reader: reader).collect(content) { [weak self] urls in
            self?.addToTray(urls, dropID: dropID)
        }
    }

    private func sendViaAirDrop(_ content: DroppedContent, from reader: DroppedContentReader) {
        if case .link(let url, _) = content {
            sendViaAirDrop([url])
            return
        }
        DropIntake(folder: .airDropStaging, reader: reader).collect(content) { [weak self] urls in
            self?.sendViaAirDrop(urls)
        }
    }

    private func airDropItem(for url: URL) -> URL {
        guard url.isFileURL, url.pathExtension.lowercased() == "webloc" else { return url }
        do {
            return try DroppedFile.linkAddress(inWebloc: Data(contentsOf: url)) ?? url
        } catch {
            Logger.app.info("Sending the link file itself: \(error.localizedDescription, privacy: .public)")
            return url
        }
    }
}
