import SwiftUI

/// A short task list: tick tasks off, star the ones that matter, add one from the pill at the bottom.
struct TodosWidget: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let todos = model.todos
        let tasks = todos.items.inDisplayOrder
        VStack(spacing: LofiMetric.gap) {
            TodosHeader(todos: todos)
            if tasks.isEmpty {
                WidgetCaption(text: "Nothing to do")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.opacity)
            } else {
                ScrollView {
                    // Not lazy: a lazy stack drops the removal transition of a deleted row.
                    VStack(spacing: 2) {
                        ForEach(tasks) { item in
                            TodoRow(item: item, todos: todos)
                                .transition(.todoRow)
                        }
                    }
                }
                .scrollIndicators(.never)
            }
            NewTaskEntry(todos: todos)
        }
    }
}

extension AnyTransition {
    /// A task grows in from its checkbox and shrinks back into it when deleted.
    fileprivate static var todoRow: AnyTransition {
        .scale(scale: 0.85, anchor: .leading).combined(with: .opacity)
    }
}

/// The spring every change to the list shares, or a plain fade for Reduce Motion. Each one runs once
/// and ends when the rows settle.
private struct TodoMotion {
    let reduceMotion: Bool

    var change: Animation {
        reduceMotion ? .smooth(duration: 0.2) : .notchTab
    }

    /// The row waits for its check to land before it travels to its group.
    var reorder: Animation {
        reduceMotion ? .smooth(duration: 0.2) : .notchTab.delay(0.16)
    }
}

private struct TodosHeader: View {
    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let todos: TodoStore

    var body: some View {
        HStack(spacing: 4) {
            WidgetTitle(text: "To-dos")
            if todos.hasCompletedItems {
                Button(action: clearCompleted) {
                    Image(systemName: "trash").foregroundStyle(theme.muted)
                }
                .buttonStyle(NotchGhostButtonStyle(size: WidgetRhythm.titleRowHeight))
                .help("Remove completed tasks")
                .accessibilityLabel("Remove completed tasks")
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
            WidgetCount(value: todos.openCount)
                .accessibilityLabel("Open tasks")
                .accessibilityValue("\(todos.openCount)")
        }
        .frame(height: WidgetRhythm.titleRowHeight)
    }

    private func clearCompleted() {
        withAnimation(TodoMotion(reduceMotion: reduceMotion).change, todos.clearCompleted)
    }
}

private struct TodoRow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let item: TodoItem
    let todos: TodoStore
    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 2) {
            Button(action: toggle) { TodoCheckbox(isDone: item.isDone) }
                .buttonStyle(NotchGhostButtonStyle(size: 22))
                .accessibilityLabel(item.isDone ? "Mark as not done" : "Mark as done")
            Text(item.title)
                .font(LofiFont.label(13, weight: .regular))
                .strikethrough(item.isDone, color: theme.muted)
                .foregroundStyle(item.isDone ? theme.muted : theme.text)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 2)
                .animation(motion.change, value: item.isDone)
                .help(item.title)
            if isHovering {
                RowGlyphButton(systemImage: "xmark", tint: theme.muted, action: delete)
                    .help("Delete task")
                    .accessibilityLabel("Delete task")
                    .transition(.opacity)
            }
            if isHovering || item.isFavorite {
                RowGlyphButton(
                    systemImage: item.isFavorite ? "star.fill" : "star",
                    tint: item.isFavorite ? theme.accent : theme.muted,
                    action: toggleFavorite
                )
                .help(item.isFavorite ? "Remove from favorites" : "Favorite: keep at the top")
                .accessibilityLabel(item.isFavorite ? "Remove from favorites" : "Add to favorites")
                .transition(.opacity)
            }
        }
        .padding(.trailing, 2)
        .frame(height: WidgetRhythm.rowHeight)
        .rowHighlight(isHovering)
        .onHover { isHovering = $0 }
        .animation(.notchHover, value: isHovering)
    }

    private var motion: TodoMotion {
        TodoMotion(reduceMotion: reduceMotion)
    }

    private func toggle() {
        let isCompleting = !item.isDone
        withAnimation(motion.reorder) { todos.toggle(item.id) }
        if isCompleting {
            model.eyeTracker.play(.happy)
        }
    }

    private func toggleFavorite() {
        withAnimation(motion.change) { todos.toggleFavorite(item.id) }
    }

    private func delete() {
        withAnimation(motion.change) { todos.delete(item.id) }
    }
}

/// An accent ring that fills and gains its checkmark with a quick overshoot. It carries its own spring
/// so the check lands before the row starts to move.
private struct TodoCheckbox: View {
    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let isDone: Bool

    var body: some View {
        ZStack {
            Circle().strokeBorder(theme.accent, lineWidth: 1.5)
            Circle()
                .fill(theme.accent)
                .scaleEffect(isDone ? 1 : 0.2)
                .opacity(isDone ? 1 : 0)
            Image(systemName: "checkmark")
                .font(.system(size: 8, weight: .heavy))
                .foregroundStyle(theme.onAccent)
                .scaleEffect(isDone ? 1 : 0.2)
                .opacity(isDone ? 1 : 0)
        }
        .frame(width: 16, height: 16)
        .animation(reduceMotion ? .smooth(duration: 0.15) : .notchPress, value: isDone)
    }
}

/// The "Add a task" pill, which turns into a text field when clicked. Return adds the task and keeps the
/// field open for the next one; Escape, or clicking away with nothing typed, brings the pill back.
private struct NewTaskEntry: View {
    private static let height: CGFloat = 28

    @Environment(AppModel.self) private var model
    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let todos: TodoStore
    @State private var isAdding = false
    @State private var draft = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        ZStack(alignment: .leading) {
            if isAdding {
                field
                    // A text field is an AppKit view once focused: it is moved and faded, never scaled.
                    .transition(.opacity.combined(with: .offset(y: 4)))
            } else {
                Button(action: beginAdding) {
                    HStack(spacing: 5) {
                        Image(systemName: "plus").font(.system(size: 10, weight: .bold))
                        Text("Add a task")
                    }
                }
                .buttonStyle(NotchButtonStyle(isProminent: true))
                .transition(reduceMotion ? .opacity : .scale(scale: 0.85, anchor: .leading).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: Self.height)
        .animation(TodoMotion(reduceMotion: reduceMotion).change, value: isAdding)
        .reportsTyping(isFocused, to: model.coordinator)
        .onChange(of: isFocused) { _, focused in
            if !focused && draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                isAdding = false
            }
        }
    }

    private var field: some View {
        HStack(spacing: 5) {
            Image(systemName: "plus")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(theme.accent)
            TextField("", text: $draft, prompt: Text("New task...").foregroundStyle(theme.muted))
                .textFieldStyle(.plain)
                .font(LofiFont.label(13, weight: .regular))
                .foregroundStyle(theme.text)
                .tint(theme.accent)
                .focused($isFocused)
                .onSubmit(addDraft)
                .onExitCommand(perform: stopAdding)
                // Focus is requested one turn after the field is installed; asking during the same
                // update that creates it is ignored. The task runs once and ends.
                .task { isFocused = true }
                .accessibilityLabel("New task")
        }
        .padding(.horizontal, 10)
        .frame(height: Self.height)
        .widgetInset()
        .overlay(
            RoundedRectangle(cornerRadius: LofiMetric.controlRadius, style: .continuous)
                .strokeBorder(theme.accent.opacity(0.5), lineWidth: 0.5)
        )
    }

    private func beginAdding() {
        isAdding = true
    }

    private func addDraft() {
        withAnimation(TodoMotion(reduceMotion: reduceMotion).change) { todos.add(title: draft) }
        draft = ""
        isFocused = true
    }

    private func stopAdding() {
        draft = ""
        isFocused = false
        isAdding = false
    }
}
