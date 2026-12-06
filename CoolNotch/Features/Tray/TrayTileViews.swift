import SwiftUI

enum TrayTileMetric {
    static let width: CGFloat = 84
    static let thumbnailSide: CGFloat = 54
    /// Two lines of the file name, or one row of hover actions.
    static let captionHeight: CGFloat = 28
    static let inset: CGFloat = 5
}

/// One file in the tray.
struct TrayItemTile: View {
    @Environment(AppModel.self) private var model
    let item: TrayItem
    /// Items of an expanded stack sit on a card tone so they still read as one drop.
    let isInExpandedStack: Bool
    /// Nil until the tile appears; resolving a bookmark touches the disk, so only visible tiles do it.
    @State private var location: TrayItemLocation?
    @State private var thumbnail: NSImage?
    @State private var isHovering = false

    private var isMissing: Bool { location == .missing }

    var body: some View {
        TrayTileChrome(emphasis: emphasis) {
            TrayThumbnail(image: thumbnail, placeholderSymbol: isMissing ? "doc.questionmark" : "doc")
        } caption: {
            TrayTileCaption(name: item.displayName, problem: isMissing ? "Missing" : nil)
                .opacity(isHovering ? 0 : 1)
        }
        .overlay { dragSource }
        .overlay(alignment: .bottom) { hoverActions }
        .overlay(alignment: .topTrailing) { assistantMenu }
        .onHover { isHovering = $0 }
        .trayHoverSpring(isHovering)
        .help(isMissing ? "\(item.displayName) was deleted or moved to the Trash." : item.displayName)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(isMissing ? "\(item.displayName), missing" : item.displayName)
        // Ends when the thumbnail is in, or when the tile scrolls away or the tray closes.
        .task(id: item.id, priority: .utility) { await load() }
    }

    private var dragSource: some View {
        TrayDragSource(
            fileURLs: { currentFileURLs },
            menuActions: { actions + assistantActions },
            filesMovedOut: { model.removeFromTray([item.id]) },
            pasteRequested: model.pasteIntoTray
        )
    }

    @ViewBuilder private var hoverActions: some View {
        if isHovering {
            TrayActionRow(actions: actions)
                .transition(.trayHoverControl)
        }
    }

    @ViewBuilder private var assistantMenu: some View {
        if isHovering, let fileURL = location?.fileURL, DocumentTextReader.canRead(fileURL) {
            TrayAssistantMenu(fileURL: fileURL)
                .transition(.opacity)
        }
    }

    private var emphasis: TrayTileEmphasis {
        if isHovering { return .hovered }
        return isInExpandedStack ? .grouped : .resting
    }

    private var currentFileURLs: [URL] {
        model.tray.location(of: item).fileURL.map { [$0] } ?? []
    }

    /// A missing file can only be removed; everything else needs the file.
    private var actions: [TrayAction] {
        let remove = TrayAction.remove([item.id], from: model)
        guard !isMissing else { return [remove] }
        let files = TrayFileActions(model: model) { currentFileURLs }
        return [files.airDrop, files.reveal, files.copy, remove]
    }

    private var assistantActions: [TrayAction] {
        guard let fileURL = location?.fileURL, DocumentTextReader.canRead(fileURL) else { return [] }
        return TrayAssistantAction.available(systemLanguage: Locale.current.language).map { action in
            TrayAction(title: action.title, systemImage: action.systemImage) {
                model.trayAssistant.run(action, on: fileURL)
            }
        }
    }

    private func load() async {
        let resolved = model.tray.location(of: item)
        location = resolved
        guard let fileURL = resolved.fileURL else { return }
        thumbnail = await model.trayThumbnails.thumbnail(for: item, fileURL: fileURL)
    }
}

/// Everything from one drop, folded into a single tile. A click unfolds it; a drag takes all of it.
struct TrayStackTile: View {
    @Environment(AppModel.self) private var model
    let stack: TrayStack
    let expand: () -> Void
    @State private var thumbnail: NSImage?
    @State private var isHovering = false

    var body: some View {
        TrayTileChrome(emphasis: isHovering ? .hovered : .resting) {
            TrayStackArtwork(image: thumbnail)
        } caption: {
            TrayTileCaption(name: "\(stack.items.count) items", detail: stack.items.first?.displayName)
                .opacity(isHovering ? 0 : 1)
        }
        .overlay { dragSource }
        .overlay(alignment: .bottom) { hoverActions }
        .onHover { isHovering = $0 }
        .trayHoverSpring(isHovering)
        .help("\(stack.items.count) items dropped together. Click to unfold.")
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Stack of \(stack.items.count) items")
        // Ends when the first item's thumbnail is in, or when the tile goes away.
        .task(id: stack.id, priority: .utility) { await loadThumbnail() }
    }

    private var dragSource: some View {
        TrayDragSource(
            fileURLs: { currentFileURLs },
            menuActions: { [unfold, files.airDrop, files.reveal, files.copy, remove] },
            clicked: expand,
            filesMovedOut: { model.removeFromTray(stack.itemIDs) },
            pasteRequested: model.pasteIntoTray
        )
    }

    /// The row has room for four, so revealing a whole stack stays in the context menu.
    @ViewBuilder private var hoverActions: some View {
        if isHovering {
            TrayActionRow(actions: [unfold, files.airDrop, files.copy, remove])
                .transition(.trayHoverControl)
        }
    }

    private var currentFileURLs: [URL] {
        stack.items.compactMap { model.tray.location(of: $0).fileURL }
    }

    private var unfold: TrayAction {
        TrayAction(title: "Unfold Stack", systemImage: "rectangle.expand.vertical", perform: expand)
    }

    private var files: TrayFileActions {
        TrayFileActions(model: model) { currentFileURLs }
    }

    private var remove: TrayAction {
        TrayAction.remove(stack.itemIDs, from: model)
    }

    private func loadThumbnail() async {
        guard let first = stack.items.first, let fileURL = model.tray.location(of: first).fileURL else { return }
        thumbnail = await model.trayThumbnails.thumbnail(for: first, fileURL: fileURL)
    }
}

/// Stands in front of an unfolded stack's items and folds them back into one tile.
struct TrayStackHandle: View {
    @Environment(\.lofi) private var theme
    let stack: TrayStack
    let collapse: () -> Void

    var body: some View {
        Button(action: collapse) {
            VStack(spacing: 4) {
                Image(systemName: "rectangle.compress.vertical")
                    .font(.system(size: 11, weight: .semibold))
                Text("\(stack.items.count)")
                    .font(LofiFont.counter(11))
            }
            .foregroundStyle(theme.muted)
        }
        .buttonStyle(TrayStackHandleStyle())
        .padding(.top, TrayTileMetric.inset)
        .help("Fold these \(stack.items.count) items back into a stack.")
        .accessibilityLabel("Fold stack of \(stack.items.count) items")
    }
}

/// The handle on the shared control surface, so it brightens under the pointer and squashes when pressed.
private struct TrayStackHandleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ControlFace(isPressed: configuration.isPressed, tone: .plain) {
            configuration.label
                .frame(width: 26, height: TrayTileMetric.thumbnailSide)
        }
    }
}

/// The three actions that need the files themselves. URLs are resolved when an action runs, so a file
/// renamed while the tray is open is still found.
struct TrayFileActions {
    let model: AppModel
    let fileURLs: () -> [URL]

    var airDrop: TrayAction {
        TrayAction(title: "Send via AirDrop", systemImage: "dot.radiowaves.left.and.right") { [model, fileURLs] in
            model.sendViaAirDrop(fileURLs())
        }
    }

    var reveal: TrayAction {
        TrayAction(title: "Reveal in Finder", systemImage: "folder") { [model, fileURLs] in
            model.revealInFinder(fileURLs())
        }
    }

    var copy: TrayAction {
        TrayAction(title: "Copy", systemImage: "doc.on.doc") { [model, fileURLs] in
            model.copyToClipboard(fileURLs())
        }
    }
}

extension TrayAction {
    static func remove(_ itemIDs: Set<TrayItem.ID>, from model: AppModel) -> TrayAction {
        TrayAction(title: "Remove from tray", systemImage: "xmark") { model.removeFromTray(itemIDs) }
    }
}
