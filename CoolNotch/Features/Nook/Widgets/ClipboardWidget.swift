import SwiftUI

/// Recent copies; clicking one puts it back on the clipboard.
struct ClipboardWidget: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let items = model.clipboard.history.items
        VStack(spacing: LofiMetric.gap) {
            ClipboardHeader(count: items.count)
            if items.isEmpty {
                WidgetMessage(
                    systemImage: "doc.on.clipboard",
                    message: "Nothing copied yet\nNew copies land here"
                )
                .transition(.opacity)
            } else {
                ScrollView {
                    // Not lazy: a lazy stack drops the removal transition of a row, and the history is
                    // capped at twenty entries.
                    VStack(spacing: 4) {
                        ForEach(items) { item in
                            ClipboardRow(item: item).transition(rowTransition)
                        }
                    }
                }
                .scrollIndicators(.never)
                // Rows are wide and can be two lines tall, so they are tiles rather than capsules.
                .environment(\.notchButtonShape, .roundedRectangle)
            }
        }
        // A new copy springs in at the top and a removed one closes up; it ends when the rows settle.
        .animation(reduceMotion ? .smooth(duration: 0.2) : .notchTab, value: items.map(\.id))
    }

    private var rowTransition: AnyTransition {
        reduceMotion ? .opacity : .scale(scale: 0.85, anchor: .top).combined(with: .opacity)
    }
}

private struct ClipboardHeader: View {
    @Environment(AppModel.self) private var model
    @Environment(\.lofi) private var theme
    let count: Int

    var body: some View {
        HStack(spacing: 4) {
            WidgetTitle(text: "Clipboard")
            if count > 0 {
                Button(action: model.clipboard.removeAll) {
                    Image(systemName: "trash").foregroundStyle(theme.muted)
                }
                .buttonStyle(NotchGhostButtonStyle(size: WidgetRhythm.titleRowHeight))
                .help("Clear clipboard history")
                .accessibilityLabel("Clear clipboard history")
                .transition(.scale(scale: 0.6).combined(with: .opacity))
                WidgetCount(value: count)
                    .accessibilityLabel("Copied items")
                    .accessibilityValue("\(count)")
            }
        }
        .frame(height: WidgetRhythm.titleRowHeight)
    }
}

private struct ClipboardRow: View {
    /// Long enough to notice the confirmation, short enough that the row is ready for the next click.
    private static let confirmationDuration: Duration = .seconds(1.2)
    /// Room at the row's trailing edge for the checkmark or the remove glyph.
    private static let trailingSlot: CGFloat = 20

    @Environment(AppModel.self) private var model
    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let item: ClipboardItem
    @State private var isHovering = false
    @State private var didCopy = false

    var body: some View {
        Button(action: copy) {
            ClipboardPreview(content: item.content)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.trailing, Self.trailingSlot - 8)
                .padding(.horizontal, -4)
        }
        .buttonStyle(NotchButtonStyle())
        .help("Copy again")
        .overlay(alignment: .trailing) { trailingGlyph.padding(.trailing, 3) }
        .onHover { isHovering = $0 }
        // The confirmation and the remove glyph pop in and out with one spring each.
        .animation(reduceMotion ? nil : .notchHover, value: isHovering)
        .animation(reduceMotion ? nil : .notchTab, value: didCopy)
        .task(id: didCopy) { await resetConfirmation() }
    }

    @ViewBuilder private var trailingGlyph: some View {
        if didCopy {
            Image(systemName: "checkmark")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(theme.accent)
                .frame(width: Self.trailingSlot, height: Self.trailingSlot)
                .accessibilityLabel("Copied")
                .transition(.scale(scale: 0.4).combined(with: .opacity))
        } else if isHovering {
            RowGlyphButton(systemImage: "xmark", tint: theme.muted) { model.clipboard.remove(item.id) }
                .help("Remove from history")
                .accessibilityLabel("Remove from history")
                .transition(.opacity)
        }
    }

    private func copy() {
        model.pasteboardWatcher.copy(item.content)
        didCopy = true
    }

    /// Stop point: runs once per copy and ends after the confirmation, or when the row goes away.
    private func resetConfirmation() async {
        guard didCopy else { return }
        do {
            try await Task.sleep(for: Self.confirmationDuration)
        } catch {
            return // The row went away; nothing to reset.
        }
        didCopy = false
    }
}

private struct ClipboardPreview: View {
    @Environment(\.lofi) private var theme
    let content: ClipboardItem.Content

    var body: some View {
        switch content {
        case .text(let text):
            Text(text.trimmingCharacters(in: .whitespacesAndNewlines))
                .font(LofiFont.label(12, weight: .regular))
                .foregroundStyle(theme.text)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
        case .link(let url):
            Label(url.host() ?? url.absoluteString, systemImage: "link")
                .font(LofiFont.label(12, weight: .regular))
                .foregroundStyle(theme.text)
                .lineLimit(1)
        case .image(let data):
            if let image = NSImage(data: data) {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(height: 28)
                    .clipShape(RoundedRectangle(cornerRadius: LofiMetric.controlRadius, style: .continuous))
                    .accessibilityLabel("Copied image")
            } else {
                Label("Image", systemImage: "photo")
                    .font(LofiFont.label(12, weight: .regular))
                    .foregroundStyle(theme.muted)
            }
        }
    }
}
