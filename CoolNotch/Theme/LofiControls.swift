import SwiftUI

/// The "Prefer round buttons" setting: capsules or rounded rectangles for every button inside the notch.
enum NotchButtonShape {
    case capsule
    case roundedRectangle
}

extension EnvironmentValues {
    @Entry var notchButtonShape: NotchButtonShape = .capsule
}

/// A text button. The prominent variant is the accent-tinted pill used for a widget's main action
/// ("Start Timer", "Add a task"); everything else is a quiet translucent pill.
struct NotchButtonStyle: ButtonStyle {
    var isProminent = false

    func makeBody(configuration: Configuration) -> some View {
        ControlFace(isPressed: configuration.isPressed, tone: isProminent ? .accent : .plain) {
            configuration.label
                .font(LofiFont.label(13, weight: isProminent ? .semibold : .medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
        }
    }
}

/// Icon-only variant used for transport controls and small toolbar actions.
struct NotchIconButtonStyle: ButtonStyle {
    var size: CGFloat = 26

    func makeBody(configuration: Configuration) -> some View {
        ControlFace(isPressed: configuration.isPressed, tone: .plain) {
            configuration.label
                .font(.system(size: size * 0.5, weight: .semibold))
                .frame(width: size, height: size)
        }
    }
}

/// An icon with no background until the pointer is on it, for dense rows like media transport.
struct NotchGhostButtonStyle: ButtonStyle {
    var size: CGFloat = 30

    func makeBody(configuration: Configuration) -> some View {
        ControlFace(isPressed: configuration.isPressed, tone: .ghost) {
            configuration.label
                .font(.system(size: size * 0.55, weight: .semibold))
                .frame(width: size, height: size)
        }
    }
}

/// The surface every button shares: it brightens under the pointer and squashes when pressed, then
/// springs back. The hover state lives here because a `ButtonStyle` cannot hold state.
struct ControlFace<Label: View>: View {
    enum Tone {
        case plain
        case accent
        case ghost
    }

    @Environment(\.notchButtonShape) private var shape
    @Environment(\.lofi) private var theme
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false

    let isPressed: Bool
    let tone: Tone
    @ViewBuilder let label: Label

    var body: some View {
        label
            .foregroundStyle(tone == .accent ? theme.accent : theme.text)
            .background(background)
            .opacity(isEnabled ? 1 : 0.4)
            .scaleEffect(isPressed && !reduceMotion ? 0.9 : 1)
            .contentShape(Rectangle())
            .onHover { isHovered = $0 && isEnabled }
            .animation(.notchPress, value: isPressed)
            .animation(.easeOut(duration: 0.14), value: isHovered)
    }

    private var fill: Color {
        switch tone {
        case .accent: isPressed || isHovered ? theme.accent.opacity(0.3) : theme.accentWash
        case .plain: isPressed ? theme.line : (isHovered ? theme.hover : theme.raised)
        case .ghost: isPressed || isHovered ? theme.raised : .clear
        }
    }

    @ViewBuilder
    private var background: some View {
        switch shape {
        case .capsule: Capsule().fill(fill)
        case .roundedRectangle: RoundedRectangle(cornerRadius: LofiMetric.controlRadius, style: .continuous).fill(fill)
        }
    }
}

/// The surface a widget or stat sits on: a darker well with a faint rim, no shadow.
private struct LofiCard: ViewModifier {
    @Environment(\.lofi) private var theme

    func body(content: Content) -> some View {
        content
            .padding(LofiMetric.cardInset)
            .background(theme.surface, in: cardShape)
            .overlay(cardShape.strokeBorder(theme.line.opacity(0.7), lineWidth: 0.5))
    }

    private var cardShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: LofiMetric.cardRadius, style: .continuous)
    }
}

extension View {
    func lofiCard() -> some View {
        modifier(LofiCard())
    }
}

/// The small title at the top of a widget ("To-dos", "Notes"), written as given.
struct WidgetTitle: View {
    @Environment(\.lofi) private var theme
    let text: String

    var body: some View {
        Text(text)
            .font(LofiFont.label(12))
            .foregroundStyle(theme.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Shown when a widget can't show content yet. The message names the cause and the action fixes it.
struct WidgetMessage: View {
    @Environment(\.lofi) private var theme
    let systemImage: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: LofiMetric.gap) {
            Image(systemName: systemImage)
                .font(.system(size: 20))
                .foregroundStyle(theme.muted)
            Text(message)
                .font(LofiFont.label(12, weight: .regular))
                .foregroundStyle(theme.muted)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(NotchButtonStyle())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
