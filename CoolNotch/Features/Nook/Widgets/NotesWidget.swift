import SwiftUI

/// A page to type on, as a rounded card with its page controls along the bottom edge.
/// The notes are plain text, so the toolbar only offers what plain text can do: turn the page, add one,
/// delete one.
struct NotesWidget: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let notes = model.notes
        VStack(spacing: 2) {
            NotePage(notes: notes)
            NotesToolbar(notes: notes)
        }
        .lofiCard()
    }
}

private struct NotePage: View {
    /// TextEditor insets its text by this much on each side (the text container's line fragment padding).
    private static let editorTextInset: CGFloat = 5

    @Environment(AppModel.self) private var model
    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let notes: NotesStore
    @FocusState private var isEditing: Bool

    var body: some View {
        TextEditor(text: Binding(get: { notes.selectedNote.text }, set: notes.updateSelectedText))
            .font(LofiFont.label(13, weight: .regular))
            .foregroundStyle(theme.text)
            .tint(theme.accent)
            .scrollContentBackground(.hidden)
            .scrollIndicators(.never)
            .focused($isEditing)
            .reportsTyping(isEditing, to: model.coordinator)
            .overlay(alignment: .topLeading) {
                if notes.selectedNote.text.isEmpty {
                    Text("Write something...")
                        .font(LofiFont.label(13, weight: .regular))
                        .foregroundStyle(theme.muted)
                        .padding(.leading, Self.editorTextInset)
                        .allowsHitTesting(false)
                }
            }
            // The card's padding already clears the rounded corners, so the text lines up with the toolbar.
            .padding(.horizontal, -Self.editorTextInset)
            .accessibilityLabel("Note")
            // Turning the page nudges the text in once. The editor is an AppKit view and keeps its focus,
            // so it is moved and faded rather than replaced. Stop point: the two phases run once per
            // page change.
            .phaseAnimator(PageTurn.allCases, trigger: notes.selectedNote.id) { page, phase in
                page
                    .opacity(phase == .arriving ? 0 : 1)
                    .offset(y: phase == .arriving && !reduceMotion ? 6 : 0)
            } animation: { phase in
                phase == .arriving ? .linear(duration: 0.01) : (reduceMotion ? .smooth(duration: 0.2) : .notchTab)
            }
    }
}

/// A page change jumps to `arriving` (out of sight, slightly low) and springs back to `settled`.
private enum PageTurn: CaseIterable {
    case settled
    case arriving
}

private struct NotesToolbar: View {
    private static let buttonSize: CGFloat = 22

    let notes: NotesStore

    var body: some View {
        HStack(spacing: 3) {
            NotePageCounter(notes: notes)
            Spacer(minLength: 0)
            Button(action: notes.selectPrevious) { Image(systemName: "chevron.left") }
                .disabled(!notes.canSelectPrevious)
                .help("Previous note")
                .accessibilityLabel("Previous note")
            Button(action: notes.selectNext) { Image(systemName: "chevron.right") }
                .disabled(!notes.canSelectNext)
                .help("Next note")
                .accessibilityLabel("Next note")
            Button(action: notes.addNote) { Image(systemName: "plus") }
                .help("New note")
                .accessibilityLabel("New note")
            Button(action: notes.deleteSelectedNote) { Image(systemName: "trash") }
                .help("Delete this note")
                .accessibilityLabel("Delete this note")
        }
        .buttonStyle(NotchIconButtonStyle(size: Self.buttonSize))
        .frame(height: Self.buttonSize)
    }
}

/// Which page is open, in the corner where a notebook has its page number.
private struct NotePageCounter: View {
    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let notes: NotesStore

    var body: some View {
        let page = notes.selectedIndex + 1
        Text("\(page) / \(notes.notes.count)")
            .font(LofiFont.counter(11))
            .foregroundStyle(theme.muted)
            .lineLimit(1)
            .fixedSize()
            .contentTransition(.numericText(value: Double(page)))
            .animation(reduceMotion ? nil : .notchTab, value: page)
            .accessibilityLabel("Page \(page) of \(notes.notes.count)")
    }
}
