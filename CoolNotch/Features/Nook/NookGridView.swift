import SwiftUI

/// Widgets laid out in cells, in the user's order. Widgets are created when the nook opens and
/// destroyed when it closes, so none of them costs anything while the notch is closed.
///
/// "Show dividers" picks one of two ways to separate widgets, never both: with dividers, widgets are flat
/// sections with a hairline between them; without, the list widgets sit on cards. A hairline between
/// two bordered cards would only add noise. Widgets that bring their own surface (the round mirror, the
/// notes card, the stat cards) look the same in both modes, which keeps the row from reading as a line
/// of identical boxes.
struct NookGridView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let widgets = model.settings.nook.enabledWidgets
        let showsDividers = model.settings.nook.showDividers
        if widgets.isEmpty && model.petCompanion == nil {
            EmptyNookView()
        } else {
            HStack(spacing: 0) {
                ForEach(Array(widgets.enumerated()), id: \.element.kind) { index, placement in
                    if index > 0 && showsDividers {
                        NookDivider()
                    }
                    NookWidgetView(kind: placement.kind)
                        .frame(width: CGFloat(placement.width) * NotchLayout.cellWidth)
                }
                if let companion = model.petCompanion {
                    if !widgets.isEmpty && showsDividers {
                        NookDivider()
                    }
                    NookSection(chrome: .section) {
                        PetStatusCard(pet: companion.store, sprites: companion.sprites)
                    }
                    .frame(width: CGFloat(model.settings.pet.cardWidth) * NotchLayout.cellWidth)
                }
            }
            .environment(\.nookSeparation, showsDividers ? .dividers : .cards)
            .frame(maxWidth: .infinity)
        }
    }
}

/// How much frame a widget gets from the grid.
enum NookWidgetChrome {
    /// Sits straight on the panel floor in both modes. Only the media player: its artwork is the mass
    /// of the nook, and a card around it would level it with the utility widgets.
    case open
    /// Draws its own surface: the mirror's disc, the notes card, the Pulse stat cards.
    case tile
    /// A flat section between dividers, or a card when dividers are off.
    case section
}

enum NookSeparation {
    case dividers
    case cards
}

extension EnvironmentValues {
    @Entry var nookSeparation = NookSeparation.dividers
}

extension NookWidgetKind {
    var chrome: NookWidgetChrome {
        switch self {
        case .mediaPlayer: .open
        case .mirror, .notes, .pulse: .tile
        case .calendar, .shortcuts, .todos, .timer, .clipboard: .section
        }
    }
}

struct NookWidgetView: View {
    let kind: NookWidgetKind

    var body: some View {
        NookSection(chrome: kind.chrome) {
            switch kind {
            case .mediaPlayer: MediaPlayerWidget()
            case .mirror: MirrorWidget()
            case .notes: NotesWidget()
            case .calendar: CalendarWidget()
            case .shortcuts: ShortcutsWidget()
            case .todos: TodosWidget()
            case .timer: TimerWidget()
            case .clipboard: ClipboardWidget()
            case .pulse: PulseWidget()
            }
        }
    }
}

/// Gives every widget the same outer rhythm: neighbours end up `LofiMetric.gap` apart when carded, and
/// flat content keeps clear of the dividers.
private struct NookSection<Content: View>: View {
    private static var flatInset: CGFloat { LofiMetric.gap + 2 }
    private static var openInset: CGFloat { LofiMetric.gap + 2 }
    private static var tileInset: CGFloat { LofiMetric.gap - 2 }

    @Environment(\.nookSeparation) private var separation
    let chrome: NookWidgetChrome
    @ViewBuilder let content: Content

    var body: some View {
        switch (chrome, separation) {
        case (.open, _):
            filled.padding(.horizontal, Self.openInset)
        case (.tile, _):
            filled.padding(.horizontal, Self.tileInset)
        case (.section, .dividers):
            filled.padding(.horizontal, Self.flatInset)
        case (.section, .cards):
            filled
                .environment(\.isOnNookCard, true)
                .lofiCard()
                .padding(.horizontal, LofiMetric.gap / 2)
        }
    }

    private var filled: some View {
        content.frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct NookDivider: View {
    @Environment(\.lofi) private var theme

    var body: some View {
        Rectangle()
            .fill(theme.line)
            .frame(width: 1)
            .padding(.vertical, LofiMetric.cardInset)
            .padding(.horizontal, (NotchLayout.dividerWidth - 1) / 2)
    }
}

private struct EmptyNookView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        WidgetMessage(
            systemImage: "square.grid.2x2",
            message: "No widgets enabled",
            actionTitle: "Choose Widgets",
            action: { model.openSettings(showing: .nook) }
        )
    }
}
