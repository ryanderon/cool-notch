import SwiftUI

/// The notch silhouette: straight sides, rounded bottom corners, and small outward "ears" at the top that
/// melt into the menu bar the way the physical notch does. Both radii animate, so the shape morphs smoothly.
struct NotchShape: Shape {
    /// The widest ears any presentation uses; the panel reserves this much room on each side.
    static let maximumEarRadius: CGFloat = 10
    /// Liquid Glass draws a bright rim along the whole outline of its shape, top edge included, and on the
    /// notch that reads as a white line across the top of the screen. The shape is this much taller than
    /// what is shown, and the extra is pushed above the window, taking the top rim with it.
    static let topOverscan: CGFloat = 12

    var earRadius: CGFloat
    var bottomRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(earRadius, bottomRadius) }
        set {
            earRadius = newValue.first
            bottomRadius = newValue.second
        }
    }

    /// `rect` includes the ears: the body spans from `minX + earRadius` to `maxX - earRadius`.
    /// Every corner is a true arc, so the ears stay tangent to the menu bar at any size.
    /// Above the ears sits a straight strip `topOverscan` tall, which the shell slides off the top of the
    /// window: it only exists to carry the shape's upper edge out of sight.
    func path(in rect: CGRect) -> Path {
        let top = rect.minY + Self.topOverscan
        let ear = min(earRadius, rect.width / 4)
        let bottom = min(bottomRadius, (rect.width - 2 * ear) / 2, rect.maxY - top - ear)
        let left = rect.minX + ear
        let right = rect.maxX - ear
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: top))
        path.addArc(tangent1End: CGPoint(x: left, y: top), tangent2End: CGPoint(x: left, y: top + ear), radius: ear)
        path.addArc(tangent1End: CGPoint(x: left, y: rect.maxY), tangent2End: CGPoint(x: left + bottom, y: rect.maxY), radius: bottom)
        path.addArc(tangent1End: CGPoint(x: right, y: rect.maxY), tangent2End: CGPoint(x: right, y: rect.maxY - bottom), radius: bottom)
        path.addLine(to: CGPoint(x: right, y: top + ear))
        path.addArc(tangent1End: CGPoint(x: right, y: top), tangent2End: CGPoint(x: rect.maxX, y: top), radius: ear)
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.closeSubpath()
        return path
    }
}

extension AnyTransition {
    /// Content drops in from under the bar a beat after the shape starts growing, and leaves before it
    /// shrinks. Only opacity and offset are used: widgets contain AppKit views (text editors, the camera,
    /// the visualizer, eyes, the pet) that SwiftUI can move but cannot scale or blur.
    static var notchContent: AnyTransition {
        .asymmetric(
            insertion: .opacity.combined(with: .offset(y: -12)).animation(.notchExpand.delay(0.05)),
            removal: .opacity.animation(.easeIn(duration: 0.1))
        )
    }

    /// The tab bar is pure SwiftUI, so it can pop out of the panel's bottom edge.
    static var notchTabBar: AnyTransition {
        .scale(scale: 0.6, anchor: .top).combined(with: .opacity).combined(with: .offset(y: -14))
    }

    static var notchTabContent: AnyTransition {
        .asymmetric(
            insertion: .opacity.combined(with: .offset(y: 8)),
            removal: .opacity.animation(.easeIn(duration: 0.08))
        )
    }
}

/// Every spring overshoots on purpose: the notch should feel like something soft being stretched,
/// not a panel sliding on rails. Each one settles in about half a second and then nothing moves.
extension Animation {
    static let notchExpand = Animation.spring(duration: 0.5, bounce: 0.34)
    static let notchCollapse = Animation.spring(duration: 0.42, bounce: 0.18)
    static let notchHover = Animation.spring(duration: 0.32, bounce: 0.5)
    static let notchTab = Animation.spring(duration: 0.38, bounce: 0.32)
    /// A pressed control squashes and springs back.
    static let notchPress = Animation.spring(duration: 0.26, bounce: 0.55)
}
