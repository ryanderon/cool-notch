import SwiftUI

/// The Tray tab: a shelf for things the user needs again in a moment.
struct TrayView: View {
    private enum Stage: Equatable {
        case assistant
        case empty
        case shelf
    }

    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Stacks fold back together each time the tray opens, so it always starts compact.
    @State private var expandedStackIDs: Set<TrayStack.ID> = []

    var body: some View {
        VStack(spacing: LofiMetric.gap) {
            TrayHeader()
            ZStack { content }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .animation(settle, value: stage)
        .background(TrayPasteCatcher(pasteRequested: model.pasteIntoTray))
        .onDisappear { model.drops.notice = nil }
    }

    private var stage: Stage {
        if model.trayAssistant.state != .idle { return .assistant }
        return model.tray.items.isEmpty ? .empty : .shelf
    }

    /// Reduce Motion keeps the change but drops the bounce.
    private var settle: Animation {
        reduceMotion ? .smooth(duration: 0.2) : .notchTab
    }

    @ViewBuilder private var content: some View {
        switch stage {
        case .assistant:
            TrayAssistantPanel(assistant: model.trayAssistant)
                .transition(.opacity)
        case .empty:
            WidgetMessage(
                systemImage: "tray.and.arrow.down",
                message: "A shelf for things you need again soon.\nDrop files here, or paste."
            )
            .transition(.opacity)
        case .shelf:
            shelf
                .transition(.opacity)
        }
    }

    /// A dropped item pops into its place, a removed one shrinks away, and the tiles after it slide over;
    /// unfolding a stack is the same change, so its items fan out of the stack's tile.
    private var shelf: some View {
        let entries = TrayShelfEntry.entries(for: model.tray.items, expandedStackIDs: expandedStackIDs)
        return ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: LofiMetric.gap) {
                ForEach(entries) { entry in
                    tile(for: entry)
                        .transition(reduceMotion ? .opacity : .scale(scale: 0.6).combined(with: .opacity))
                }
            }
            .animation(settle, value: entries)
        }
        .scrollIndicators(.never)
    }

    @ViewBuilder
    private func tile(for entry: TrayShelfEntry) -> some View {
        switch entry {
        case .item(let item):
            TrayItemTile(item: item, isInExpandedStack: false)
        case .stackedItem(let item):
            TrayItemTile(item: item, isInExpandedStack: true)
        case .stack(let stack):
            TrayStackTile(stack: stack) { expandedStackIDs.insert(stack.id) }
        case .handle(let stack):
            TrayStackHandle(stack: stack) { expandedStackIDs.remove(stack.id) }
        }
    }
}

/// Title, count, the last notice, and the two actions that concern the whole tray.
private struct TrayHeader: View {
    static let height: CGFloat = 26

    @Environment(AppModel.self) private var model
    @Environment(\.lofi) private var theme

    var body: some View {
        let itemCount = model.tray.items.count
        HStack(spacing: LofiMetric.gap) {
            WidgetTitle(text: "Files Tray")
                .fixedSize()
            if itemCount > 0 {
                Text("\(itemCount)")
                    .font(LofiFont.counter(12))
                    .foregroundStyle(theme.muted)
                    .contentTransition(.numericText())
                    .animation(.notchTab, value: itemCount)
            }
            if let notice = model.drops.notice {
                TrayNoticeLine(notice: notice)
            }
            Spacer(minLength: 0)
            Button("Paste", action: model.pasteIntoTray)
                .buttonStyle(NotchButtonStyle())
                .help("Paste the clipboard into the tray. Click the tray first to use Command-V.")
                .accessibilityLabel("Paste into Tray")
            if itemCount > 0 {
                Button("Clear", action: model.clearTray)
                    .buttonStyle(NotchButtonStyle())
                    .help("Remove everything from the tray. Files on disk stay where they are.")
                    .accessibilityLabel("Clear Tray")
                    .transition(.opacity.combined(with: .scale(scale: 0.8)))
            }
        }
        .frame(height: Self.height)
        .animation(.notchTab, value: itemCount > 0)
        .animation(.smooth(duration: 0.2), value: model.drops.notice)
    }
}

private struct TrayNoticeLine: View {
    @Environment(\.lofi) private var theme
    let notice: TrayNotice

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "exclamationmark.circle")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(theme.signal)
            Text(notice.message)
                .font(LofiFont.label(12, weight: .regular))
                .foregroundStyle(theme.muted)
                .lineLimit(1)
        }
        .help(notice.message)
        .accessibilityElement(children: .combine)
        .transition(.opacity)
    }
}
