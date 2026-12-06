import SwiftUI

struct NotchRootView: View {
    let model: AppModel

    var body: some View {
        if let layout = model.layout, let placement = model.placement {
            NotchShellView(layout: layout, isHandler: placement.geometry.kind == .handler)
                .environment(model)
                .environment(\.lofi, model.settings.theme.theme)
        }
    }
}

/// The shape that morphs between presentations. Content views never size the shape;
/// NotchLayout does, so the window, tracking area, and view always agree.
private struct NotchShellView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.lofi) private var theme
    @Namespace private var glassSpace
    let layout: NotchLayout
    let isHandler: Bool

    private var presentation: NotchPresentation { model.coordinator.presentation }
    private var isHovering: Bool { model.coordinator.isPointerInside }
    private var trackTitleWidth: CGFloat? { model.trackTitleWidth }

    private var size: CGSize {
        layout.size(for: presentation, isHovering: isHovering, trackTitleWidth: trackTitleWidth)
    }

    /// The shape, and under it the tab bar. Both ride the same springs, so the bar pops out of the panel
    /// as the panel lands.
    var body: some View {
        // One container for both glass shapes: when the tab bar leaves the panel's edge the two flow apart
        // like a drop, instead of one blurred rectangle appearing under another.
        GlassEffectContainer(spacing: model.settings.glass.recipe.mergeDistance) {
            VStack(spacing: NotchLayout.tabBarGap) {
                shell
                    .glassEffectID("panel", in: glassSpace)
                    .offset(x: layout.horizontalOffset(for: presentation))
                if layout.showsTabBar(for: presentation, isHovering: isHovering) {
                    NotchTabBar(presentation: presentation, glassSpace: glassSpace)
                        .transition(reduceMotion ? .opacity : .notchTabBar)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(morph(presentation.isExpanded ? .notchExpand : .notchCollapse), value: presentation)
        .animation(morph(trackTitleWidth == nil ? .notchCollapse : .notchExpand), value: trackTitleWidth)
        .animation(morph(.notchHover), value: isHovering)
        .environment(\.notchButtonShape, model.settings.general.preferRoundButtons ? .capsule : .roundedRectangle)
    }

    private var shell: some View {
        NotchContentView(presentation: presentation, layout: layout)
            .frame(width: size.width, height: size.height, alignment: .top)
            .padding(.horizontal, earRadius)
            .padding(.top, NotchShape.topOverscan)
            .background(NotchBackground(presentation: presentation, shape: shape, layout: layout, isHandler: isHandler))
            .clipShape(shape)
            .contentShape(shape)
            .compositingGroup()
            .glassEffect(panelGlass, in: shape)
            .background(NotchGlow(shape: shape, pulse: model.coordinator.attention))
            .contextMenu {
                Button("Settings…", action: model.openSettings)
                Button("Quit CoolNotch") { NSApplication.shared.terminate(nil) }
            }
            // Slides the shape's extra strip off the top of the window (see `NotchShape.topOverscan`).
            .padding(.top, -NotchShape.topOverscan)
    }

    /// Glass only once the shape has grown into a panel, and only when the background setting asks for it.
    private var panelGlass: Glass {
        guard presentation.isExpanded, model.settings.general.nookBackground == .liquidGlass else { return .identity }
        return NotchGlass.material(model.settings.glass.recipe, theme: theme)
    }

    /// Reduce Motion keeps the morph but drops the bounce.
    private func morph(_ spring: Animation) -> Animation {
        reduceMotion ? .smooth(duration: 0.25) : spring
    }

    private var shape: NotchShape {
        NotchShape(earRadius: earRadius, bottomRadius: bottomCornerRadius)
    }

    /// The closed notch has no ears so it matches the physical notch exactly.
    private var earRadius: CGFloat {
        switch presentation {
        case .closed: 0
        case .liveActivity: 6
        case .open, .dropArea, .teleprompter: NotchShape.maximumEarRadius
        }
    }

    private var bottomCornerRadius: CGFloat {
        switch presentation {
        case .closed: isHandler ? size.height / 2 : (isHovering ? 10 : 8)
        case .liveActivity(let activity):
            trackTitleWidth == nil && !layout.showsPermissionBanner(for: activity) ? 12 : 18
        case .open: 34
        case .dropArea, .teleprompter: 28
        }
    }
}

private struct NotchContentView: View {
    @Environment(\.lofi) private var theme
    let presentation: NotchPresentation
    let layout: NotchLayout

    var body: some View {
        ZStack(alignment: .top) {
            switch presentation {
            case .closed:
                ClosedNotchView(layout: layout)
                    .transition(.notchContent)
            case .liveActivity(let activity):
                LiveActivityView(activity: activity, layout: layout)
                    .id(activity.kind)
                    .transition(.notchContent)
            case .open(let tab):
                OpenNotchView(tab: tab, layout: layout)
                    .frame(size: layout.size(for: presentation, isHovering: false))
                    .transition(.notchContent)
            case .dropArea:
                DropAreaView(layout: layout)
                    .frame(size: layout.size(for: presentation, isHovering: false))
                    .transition(.notchContent)
            case .teleprompter:
                TeleprompterView(layout: layout)
                    .frame(size: layout.size(for: presentation, isHovering: false))
                    .transition(.notchContent)
            }
        }
        .foregroundStyle(theme.text)
    }
}

private extension View {
    /// Large content is laid out once at its final size and only clipped by the morphing shape; letting it
    /// follow the animated frame would re-layout (and visibly squeeze) every widget on every frame.
    func frame(size: CGSize) -> some View {
        frame(width: size.width, height: size.height, alignment: .top)
    }
}
