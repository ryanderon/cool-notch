import SwiftUI

extension EnvironmentValues {
    /// True for widgets the grid has placed on a lofi card. Fields and rows read it to stay one tone
    /// lighter than whatever is behind them.
    @Entry var isOnNookCard = false
}

enum WidgetRhythm {
    /// Every widget's first row is this tall, with or without toolbar buttons, so titles share a baseline
    /// across the nook.
    static let titleRowHeight: CGFloat = 18
    /// One line of a widget list (a task, a clipboard entry): tall enough for a round control.
    static let rowHeight: CGFloat = 24
}

enum WidgetInsetEmphasis {
    case resting
    case hovered
}

/// The fill behind a text field or a list row inside a widget.
private struct WidgetInset: ViewModifier {
    @Environment(\.lofi) private var theme
    @Environment(\.isOnNookCard) private var isOnCard
    let emphasis: WidgetInsetEmphasis

    func body(content: Content) -> some View {
        content.background(fill, in: RoundedRectangle(cornerRadius: LofiMetric.controlRadius, style: .continuous))
    }

    private var fill: Color {
        switch emphasis {
        case .hovered: theme.hover
        case .resting: isOnCard ? theme.raised : theme.surface
        }
    }
}

/// A list row is bare until the pointer is on it, so a list reads as lines of text rather than a stack of
/// boxes. The fade is one short spring that ends when the fill settles.
private struct RowHighlight: ViewModifier {
    @Environment(\.lofi) private var theme
    let isHovering: Bool

    func body(content: Content) -> some View {
        content
            .background(
                isHovering ? theme.raised : theme.raised.opacity(0),
                in: RoundedRectangle(cornerRadius: LofiMetric.controlRadius, style: .continuous)
            )
            .animation(.notchHover, value: isHovering)
    }
}

extension View {
    func widgetInset(_ emphasis: WidgetInsetEmphasis = .resting) -> some View {
        modifier(WidgetInset(emphasis: emphasis))
    }

    func rowHighlight(_ isHovering: Bool) -> some View {
        modifier(RowHighlight(isHovering: isHovering))
    }
}

/// The accent film that marks the selected one of a few choices (Focus or Break, a day in the strip).
/// It follows the "Prefer round buttons" setting so it always matches the button it sits behind.
struct SelectionWash: View {
    @Environment(\.notchButtonShape) private var shape
    @Environment(\.lofi) private var theme

    var body: some View {
        switch shape {
        case .capsule: Capsule().fill(theme.accentWash)
        case .roundedRectangle:
            RoundedRectangle(cornerRadius: LofiMetric.controlRadius, style: .continuous).fill(theme.accentWash)
        }
    }
}

/// A number at the trailing edge of a widget's title row (open tasks, clipboard entries).
struct WidgetCount: View {
    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let value: Int

    var body: some View {
        Text("\(value)")
            .font(LofiFont.counter(12))
            .foregroundStyle(theme.muted)
            .contentTransition(.numericText(value: Double(value)))
            .animation(reduceMotion ? nil : .notchTab, value: value)
    }
}

/// A thin read-only progress bar. It is redrawn only when `fraction` changes (once per second at most),
/// so it carries no animation of its own.
struct ProgressTrack: View {
    static let height: CGFloat = 4

    @Environment(\.lofi) private var theme
    let fraction: Double
    let fill: Color

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(theme.line)
                if fraction > 0 {
                    Capsule()
                        .fill(fill)
                        .frame(width: max(proxy.size.width * min(fraction, 1), Self.height))
                }
            }
        }
        .frame(height: Self.height)
    }
}

/// One line of secondary text, for the short status lines inside widgets ("Nothing to do").
struct WidgetCaption: View {
    @Environment(\.lofi) private var theme
    let text: String

    var body: some View {
        Text(text)
            .font(LofiFont.label(11, weight: .regular))
            .foregroundStyle(theme.muted)
            .lineLimit(1)
    }
}

/// A bare glyph inside a list row. The row already lights up under the pointer, so the glyph only gains
/// a fill when the pointer is on the glyph itself.
struct RowGlyphButton: View {
    let systemImage: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(tint)
        }
        .buttonStyle(NotchGhostButtonStyle(size: 20))
    }
}
