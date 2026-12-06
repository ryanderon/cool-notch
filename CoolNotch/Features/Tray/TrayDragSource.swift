import AppKit
import SwiftUI

/// Something a tray tile can do, offered both as a hover button and in the tile's context menu.
struct TrayAction: Identifiable {
    let title: String
    let systemImage: String
    let perform: () -> Void

    var id: String { title }
}

/// A view that takes ⌘V for the tray. Clicking it makes the notch panel key, and the panel then forwards
/// the standard paste command here. Until that click the shortcut stays with the app the user is in.
class TrayPasteView: NSView {
    var pasteRequested: (() -> Void)?

    override var acceptsFirstResponder: Bool { true }
    override var needsPanelToBecomeKey: Bool { true }

    // The panel is non-activating, so the first click must count.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    @objc func paste(_ sender: Any?) {
        pasteRequested?()
    }
}

/// The part of a tray tile that AppKit has to do: dragging files out (several at once for a stack, as a
/// copy, or as a move with Option), the context menu, and a plain click.
final class TrayDragSourceView: TrayPasteView {
    /// Pointer travel before a press becomes a drag, so a click with a slightly unsteady hand stays a click.
    private static let dragThreshold: CGFloat = 4
    private static let dragImageSide: CGFloat = 48

    /// Resolved when the drag starts, so a file renamed while the tray was open is still found.
    var fileURLs: () -> [URL] = { [] }
    var menuActions: () -> [TrayAction] = { [] }
    var clicked: (() -> Void)?
    /// The destination took the files as a move; they no longer belong in the tray.
    var filesMovedOut: (() -> Void)?

    private var pressEvent: NSEvent?
    private var shownMenuActions: [TrayAction] = []

    override func mouseDown(with event: NSEvent) {
        pressEvent = event
    }

    override func mouseDragged(with event: NSEvent) {
        guard let pressEvent else { return }
        let travel = hypot(
            event.locationInWindow.x - pressEvent.locationInWindow.x,
            event.locationInWindow.y - pressEvent.locationInWindow.y
        )
        guard travel >= Self.dragThreshold else { return }
        self.pressEvent = nil
        beginDrag(from: pressEvent)
    }

    override func mouseUp(with event: NSEvent) {
        guard pressEvent != nil else { return }
        pressEvent = nil
        clicked?()
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        shownMenuActions = menuActions()
        guard !shownMenuActions.isEmpty else { return nil }
        let menu = NSMenu()
        for (index, action) in shownMenuActions.enumerated() {
            let item = NSMenuItem(title: action.title, action: #selector(performMenuAction(_:)), keyEquivalent: "")
            item.target = self
            item.tag = index
            item.image = NSImage(systemSymbolName: action.systemImage, accessibilityDescription: nil)
            menu.addItem(item)
        }
        return menu
    }

    @objc private func performMenuAction(_ sender: NSMenuItem) {
        guard shownMenuActions.indices.contains(sender.tag) else { return }
        shownMenuActions[sender.tag].perform()
    }

    private func beginDrag(from event: NSEvent) {
        let urls = fileURLs()
        guard !urls.isEmpty else { return }
        let origin = convert(event.locationInWindow, from: nil)
        let items = urls.enumerated().map { index, url in
            draggingItem(for: url, at: origin, depth: index)
        }
        beginDraggingSession(with: items, event: event, source: TrayDragOutSource.begin(filesMovedOut: filesMovedOut))
    }

    /// Each file drags as its Finder icon; a stack fans out a little so it reads as several files.
    private func draggingItem(for url: URL, at point: CGPoint, depth: Int) -> NSDraggingItem {
        let item = NSDraggingItem(pasteboardWriter: url as NSURL)
        let offset = CGFloat(min(depth, 4)) * 5
        let frame = CGRect(
            x: point.x - Self.dragImageSide / 2 + offset,
            y: point.y - Self.dragImageSide / 2 - offset,
            width: Self.dragImageSide,
            height: Self.dragImageSide
        )
        item.setDraggingFrame(frame, contents: NSWorkspace.shared.icon(forFile: url.path(percentEncoded: false)))
        return item
    }
}

/// The dragging source of one drag out of the tray. A separate object from the tile's view because the
/// notch can close, and the view go away, while the drag is still in the air; AppKit must still be able to
/// ask for the allowed operation and to report how the drag ended.
final class TrayDragOutSource: NSObject, NSDraggingSource {
    /// Holds the source from the start of a drag until AppKit reports its end; there is one drag at a time.
    private static var active: TrayDragOutSource?

    private let filesMovedOut: (() -> Void)?

    static func begin(filesMovedOut: (() -> Void)?) -> TrayDragOutSource {
        let source = TrayDragOutSource(filesMovedOut: filesMovedOut)
        active = source
        return source
    }

    private init(filesMovedOut: (() -> Void)?) {
        self.filesMovedOut = filesMovedOut
    }

    /// A copy by default, so the tray never empties a folder by accident; a move when Option is down as
    /// the drag starts. Drops back onto CoolNotch are refused: the item is already in the tray.
    func draggingSession(
        _ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext
    ) -> NSDragOperation {
        guard context == .outsideApplication else { return [] }
        return NSEvent.modifierFlags.contains(.option) ? .move : .copy
    }

    /// AppKit would otherwise read Option as "force a copy", the opposite of what it means here.
    func ignoreModifierKeys(for session: NSDraggingSession) -> Bool {
        true
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        if operation.contains(.move) {
            filesMovedOut?()
        }
        Self.active = nil
    }
}

/// Puts a `TrayDragSourceView` over a tile.
struct TrayDragSource: NSViewRepresentable {
    let fileURLs: () -> [URL]
    let menuActions: () -> [TrayAction]
    var clicked: (() -> Void)?
    let filesMovedOut: () -> Void
    let pasteRequested: () -> Void

    func makeNSView(context: Context) -> TrayDragSourceView {
        TrayDragSourceView()
    }

    func updateNSView(_ view: TrayDragSourceView, context: Context) {
        view.fileURLs = fileURLs
        view.menuActions = menuActions
        view.clicked = clicked
        view.filesMovedOut = filesMovedOut
        view.pasteRequested = pasteRequested
    }
}

/// Sits behind the tray so a click on its empty space is enough to make ⌘V paste into it.
struct TrayPasteCatcher: NSViewRepresentable {
    let pasteRequested: () -> Void

    func makeNSView(context: Context) -> TrayPasteView {
        TrayPasteView()
    }

    func updateNSView(_ view: TrayPasteView, context: Context) {
        view.pasteRequested = pasteRequested
    }
}
