import SwiftUI

extension NookTab {
    var title: String {
        switch self {
        case .nook: "Nook"
        case .music: "Music"
        case .calendar: "Calendar"
        case .tray: "Tray"
        case .claude: "Claude"
        }
    }

    var systemImage: String {
        switch self {
        case .nook: "lamp.desk.fill"
        case .music: "play.fill"
        case .calendar: "calendar"
        case .tray: "tray.fill"
        case .claude: "text.bubble.fill"
        }
    }
}

/// Everything the tab bar can switch to. The teleprompter is its own presentation, not a nook tab,
/// but it sits in the bar like one.
private enum TabBarDestination: Hashable {
    case tab(NookTab)
    case teleprompter

    static let ordered: [TabBarDestination] = [.tab(.nook), .tab(.music), .tab(.calendar), .tab(.tray), .teleprompter, .tab(.claude)]

    var title: String {
        switch self {
        case .tab(let tab): tab.title
        case .teleprompter: "Teleprompter"
        }
    }

    var systemImage: String {
        switch self {
        case .tab(let tab): tab.systemImage
        case .teleprompter: "text.alignleft"
        }
    }
}

/// The pill of tabs floating under the open panel. Only the selected tab spells out its name; the
/// highlight slides between tabs on a spring.
struct NotchTabBar: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.lofi) private var theme
    @Namespace private var highlight
    let presentation: NotchPresentation
    /// Shared with the panel, so the bar's glass can morph out of it.
    let glassSpace: Namespace.ID

    private var selection: TabBarDestination? {
        switch presentation {
        case .open(let tab): .tab(tab)
        case .teleprompter: .teleprompter
        case .closed, .liveActivity, .dropArea: nil
        }
    }

    var body: some View {
        HStack(spacing: 2) {
            ForEach(TabBarDestination.ordered, id: \.self) { destination in
                TabBarItem(
                    destination: destination,
                    isSelected: destination == selection,
                    highlight: highlight
                ) { show(destination) }
                    .disabled(destination == .tab(.nook) && !model.settings.nook.isEnabled)
            }
            TabBarDivider()
            TabBarAction(systemImage: "gearshape.fill", help: "Settings", action: model.openSettings)
            TabBarAction(systemImage: "chevron.up", help: "Close", action: model.coordinator.close)
        }
        .padding(4)
        .frame(height: NotchLayout.tabBarHeight)
        .background(TabBarBackground())
        .glassEffect(glass, in: Capsule())
        .glassEffectID("tabs", in: glassSpace)
        .glassEffectTransition(.matchedGeometry)
        .animation(reduceMotion ? .smooth(duration: 0.2) : .notchTab, value: selection)
    }

    private var glass: Glass {
        guard model.settings.general.nookBackground == .liquidGlass else { return .identity }
        let recipe = model.settings.glass.recipe
        return NotchGlass.material(recipe, theme: theme).interactive(recipe.isTabBarInteractive)
    }

    private func show(_ destination: TabBarDestination) {
        switch destination {
        case .tab(let tab): model.coordinator.open(tab)
        case .teleprompter: model.coordinator.showTeleprompter()
        }
    }
}

private struct TabBarItem: View {
    @Environment(\.lofi) private var theme
    @State private var isHovered = false
    let destination: TabBarDestination
    let isSelected: Bool
    let highlight: Namespace.ID
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: destination.systemImage)
                    .font(.system(size: 12, weight: .semibold))
                if isSelected {
                    Text(destination.title)
                        .font(LofiFont.label(13, weight: .semibold))
                        .fixedSize()
                        .transition(.opacity.combined(with: .scale(scale: 0.8, anchor: .leading)))
                }
            }
            .foregroundStyle(isSelected || isHovered ? theme.text : theme.muted)
            .padding(.horizontal, isSelected ? 13 : 10)
            .frame(height: NotchLayout.tabBarHeight - 8)
            .background {
                if isSelected {
                    Capsule().fill(theme.hover).matchedGeometryEffect(id: "selection", in: highlight)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(TabPressStyle())
        .onHover { isHovered = $0 }
        .help(destination.title)
        .accessibilityLabel(destination.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct TabBarAction: View {
    @Environment(\.lofi) private var theme
    @State private var isHovered = false
    let systemImage: String
    let help: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(isHovered ? theme.text : theme.muted)
                .frame(width: NotchLayout.tabBarHeight - 8, height: NotchLayout.tabBarHeight - 8)
                .contentShape(Circle())
        }
        .buttonStyle(TabPressStyle())
        .onHover { isHovered = $0 }
        .help(help)
        .accessibilityLabel(help)
    }
}

private struct TabBarDivider: View {
    @Environment(\.lofi) private var theme

    var body: some View {
        Capsule().fill(theme.line).frame(width: 1, height: 16).padding(.horizontal, 4)
    }
}

private struct TabPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.88 : 1)
            .animation(.notchPress, value: configuration.isPressed)
    }
}

/// The bar's own fill when the panel is not glass; with glass, `NotchGlass` is the surface.
private struct TabBarBackground: View {
    @Environment(AppModel.self) private var model
    @Environment(\.lofi) private var theme

    var body: some View {
        switch model.settings.general.nookBackground {
        case .liquidGlass:
            Color.clear
        case .translucent:
            Capsule().fill(.ultraThinMaterial)
                .overlay(Capsule().fill(theme.ink.opacity(model.settings.glass.recipe.darkness)))
                .overlay(Capsule().strokeBorder(theme.line, lineWidth: 0.5))
        case .solid:
            Capsule().fill(theme.ink).overlay(Capsule().strokeBorder(theme.line, lineWidth: 0.5))
        }
    }
}
