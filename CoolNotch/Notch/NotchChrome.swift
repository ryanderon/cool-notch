import SwiftUI

/// What fills the notch shape. Hugging the hardware it is pure black, because anything else would show
/// the seam. Once it grows into a panel it takes the palette, and optionally a material.
struct NotchBackground: View {
    @Environment(AppModel.self) private var model
    @Environment(\.lofi) private var theme
    let presentation: NotchPresentation
    let shape: NotchShape
    let layout: NotchLayout
    let isHandler: Bool

    var body: some View {
        if presentation.isExpanded {
            panel
        } else {
            Color.black.opacity(isInvisibleHandler ? Self.hitTestableOpacity : 1)
        }
    }

    /// Materials exist only while the panel is expanded; they cost GPU time only while visible.
    @ViewBuilder
    private var panel: some View {
        switch model.settings.general.nookBackground {
        case .solid:
            PanelFloor(barHeight: blackTop, showsRain: showsRain, isRaining: model.isNotchVisibleToUser)
        case .translucent:
            Rectangle().fill(.ultraThinMaterial)
                .overlay { PanelShade(barHeight: blackTop, darkness: recipe.darkness) }
                .overlay { grain }
                .overlay { PanelRim(shape: shape, strength: recipe.rimLight) }
        case .liquidGlass:
            // The glass itself is applied to the whole shell (see `NotchGlass`), outside the clip, where the
            // system can bend the backdrop along the edge. In here are only the layers that sit on it.
            GlassTopFade(barHeight: blackTop, fadeHeight: recipe.topFade)
                .background { GlassVeil(strength: recipe.opacity) }
                .overlay { PanelRim(shape: shape, strength: recipe.rimLight) }
        }
    }

    private var recipe: GlassRecipe { model.settings.glass.recipe }

    /// The bar row plus the strip above it that sits off the top of the window.
    private var blackTop: CGFloat { layout.barHeight + NotchShape.topOverscan }

    private var showsRain: Bool {
        presentation.isOpen && model.settings.theme.showsRain
    }

    @ViewBuilder
    private var grain: some View {
        if theme.showsGrain {
            FilmGrainOverlay()
        }
    }

    /// A fully transparent pixel lets clicks and hovers fall through the window, so the invisible handler
    /// keeps a barely-there alpha to stay hoverable.
    private static let hitTestableOpacity = 0.01

    private var isInvisibleHandler: Bool {
        isHandler && presentation == .closed && !model.coordinator.isPointerInside
            && model.settings.general.handlerTransparent
    }
}

/// Which glass the panel and the tab bar are made of. Tinting the glass keeps its refraction and edge
/// highlights; a dark layer on top of it would hide them and leave what looks like a plain blur.
enum NotchGlass {
    static func material(_ recipe: GlassRecipe, theme: LofiTheme) -> Glass {
        let base: Glass = recipe.isClear ? .clear : .regular
        return base.tint(tintColor(recipe.tint, theme: theme).opacity(recipe.darkness))
    }

    private static func tintColor(_ tint: GlassTint, theme: LofiTheme) -> Color {
        switch tint {
        case .ink: theme.ink
        case .black: .black
        case .accent: theme.ink.mix(with: theme.accent, by: 0.4)
        }
    }
}

/// Black over the bar row, dissolving into the bare glass below it.
private struct GlassTopFade: View {
    let barHeight: CGFloat
    let fadeHeight: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            Color.black.frame(height: barHeight)
            LinearGradient(colors: [.black, .black.opacity(0)], startPoint: .top, endPoint: .bottom)
                .frame(height: fadeHeight)
            Spacer(minLength: 0)
        }
        .allowsHitTesting(false)
    }
}

/// A dark layer between the glass and the content. At zero the glass is as see-through as the system
/// draws it; at full the panel is solid and only its edge still bends the backdrop. The material only
/// exists while its strength is above zero.
private struct GlassVeil: View {
    let strength: Double

    var body: some View {
        if strength > 0 {
            Rectangle().fill(.ultraThinMaterial).opacity(strength)
        }
    }
}

/// The faint line that catches the light along the panel's lower edge.
private struct PanelRim: View {
    @Environment(\.lofi) private var theme
    let shape: NotchShape
    let strength: Double

    var body: some View {
        if strength > 0 {
            // The stroke is centered on the edge and the panel is clipped to the shape, so half of it shows.
            shape.stroke(
                LinearGradient(colors: [.clear, theme.text.opacity(strength)], startPoint: .top, endPoint: .bottom),
                lineWidth: 1.6
            )
            .allowsHitTesting(false)
        }
    }
}

/// The dark wash over a material panel: black where it meets the hardware, the palette's ink below.
private struct PanelShade: View {
    @Environment(\.lofi) private var theme
    let barHeight: CGFloat
    let darkness: Double

    var body: some View {
        VStack(spacing: 0) {
            Color.black.frame(height: barHeight)
            LinearGradient(
                stops: [
                    .init(color: .black, location: 0),
                    .init(color: theme.ink.opacity(min(darkness + 0.12, 1)), location: 0.35),
                    .init(color: theme.ink.opacity(darkness), location: 1)
                ],
                startPoint: .top, endPoint: .bottom
            )
        }
        .allowsHitTesting(false)
    }
}

/// The solid panel: black at the top, where it meets the hardware, easing into the palette's ink.
private struct PanelFloor: View {
    @Environment(\.lofi) private var theme
    let barHeight: CGFloat
    let showsRain: Bool
    let isRaining: Bool

    var body: some View {
        VStack(spacing: 0) {
            Color.black.frame(height: barHeight)
            LinearGradient(colors: [.black, theme.ink], startPoint: .top, endPoint: .bottom)
        }
        .overlay {
            if showsRain {
                RainBackdrop(streakColor: theme.muted.opacity(0.22), isRaining: isRaining)
                    .padding(.top, barHeight)
            }
        }
        .overlay {
            if theme.showsGrain {
                FilmGrainOverlay()
            }
        }
    }
}

/// The attention glow. It is the only glow in the app, so it always means "look here".
struct NotchGlow: View {
    @Environment(\.lofi) private var theme
    let shape: NotchShape
    let pulse: AttentionPulse?

    var body: some View {
        if let pulse {
            GlowBeat(shape: shape, color: pulse.tone == .signal ? theme.signal : theme.accent)
                .id(pulse.id)
                .transition(.opacity.animation(.easeOut(duration: 0.4)))
        }
    }
}

/// Five beats and then it rests; the coordinator removes the pulse shortly after, which removes this view.
private struct GlowBeat: View {
    let shape: NotchShape
    let color: Color
    @State private var isLit = false

    var body: some View {
        shape
            .fill(color)
            .blur(radius: 10)
            .opacity(isLit ? 0.85 : 0.1)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.62).repeatCount(5, autoreverses: true)) {
                    isLit = true
                }
            }
            .allowsHitTesting(false)
    }
}
