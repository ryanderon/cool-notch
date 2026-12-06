import QuartzCore

/// One capsule per eye, with no eyeball around it. The whole capsule moves with the gaze; expressions
/// reshape it (a ∩ arc when happy, chevrons when poked). It is a flat fill in the palette's tint: the design
/// handoff gave it a colored shadow, but the notch's attention glow is the only glow in the lofi look.
final class PillEyeRenderer: EyeRenderer {
    private static let gazeTravelX: CGFloat = 0.28
    private static let gazeTravelY: CGFloat = 0.22

    let rootLayer = CALayer()
    let prefersSteppedAnimation = false
    private let shape = CAShapeLayer()
    private var diameter: CGFloat = 0
    private var center = CGPoint.zero

    init(colors: EyeColors) {
        shape.fillColor = EyeColor.layerColor(colors.tint)
        rootLayer.addSublayer(shape)
    }

    func layout(in bounds: CGRect, contentsScale: CGFloat) {
        diameter = min(bounds.width, bounds.height)
        center = CGPoint(x: bounds.midX, y: bounds.midY)
        shape.contentsScale = contentsScale
    }

    func properties(for appearance: EyeAppearance, side: EyeSide) -> [EyeLayerProperty] {
        let path = PillEyeShape(diameter: diameter).path(for: appearance, side: side)
        let position = CGPoint(
            x: center.x + appearance.gazeX * diameter * Self.gazeTravelX,
            y: center.y - (appearance.gazeY * Self.gazeTravelY + appearance.bob) * diameter
        )
        return [
            EyeLayerProperty(layer: shape, keyPath: "position", value: NSValue(point: position)),
            EyeLayerProperty(layer: shape, keyPath: "path", value: path),
            EyeLayerProperty(layer: shape, keyPath: "opacity", value: appearance.brightness)
        ]
    }
}

/// The Pill eye's outline around its own center. Built in the design's y-down space, then flipped.
struct PillEyeShape {
    let diameter: CGFloat

    func path(for appearance: EyeAppearance, side: EyeSide) -> CGPath {
        let yDown: CGPath = if appearance.lowerLid > 0.4 {
            happyArc()
        } else if appearance.showsChevrons {
            chevron(pointing: side)
        } else {
            capsule(for: appearance)
        }
        var flip = CGAffineTransform(scaleX: 1, y: -1)
        return yDown.copy(using: &flip) ?? yDown
    }

    private func happyArc() -> CGPath {
        let arc = CGMutablePath()
        arc.addArc(center: CGPoint(x: 0, y: diameter * 0.22), radius: diameter * 0.3,
                   startAngle: .pi * 1.2, endAngle: .pi * 1.8, clockwise: false)
        return arc.copy(strokingWithWidth: diameter * 0.28, lineCap: .round, lineJoin: .round, miterLimit: 1)
    }

    /// The left eye shows `>` and the right eye `<`, so they squint toward each other.
    private func chevron(pointing side: EyeSide) -> CGPath {
        let direction: CGFloat = side == .left ? 1 : -1
        let chevron = CGMutablePath()
        chevron.move(to: CGPoint(x: -direction * diameter * 0.18, y: -diameter * 0.3))
        chevron.addLine(to: CGPoint(x: direction * diameter * 0.16, y: 0))
        chevron.addLine(to: CGPoint(x: -direction * diameter * 0.18, y: diameter * 0.3))
        return chevron.copy(strokingWithWidth: diameter * 0.24, lineCap: .round, lineJoin: .round, miterLimit: 1)
    }

    private func capsule(for appearance: EyeAppearance) -> CGPath {
        let width = diameter * 0.56 * appearance.scale * appearance.stretchX * (1 + 0.7 * appearance.roundness)
        var height = diameter * appearance.scale * appearance.stretchY
        if let beat = appearance.beat {
            height *= 0.45 + 0.55 * beat
        }
        height *= 1 - 0.1 * appearance.roundness
        let top = -height / 2 + height * appearance.lid * 0.92
        let bottom = height / 2 - height * appearance.lowerLid * 0.5
        let visibleHeight = max(bottom - top, diameter * 0.08)
        let bottomRadius = min(width, visibleHeight) / 2
        let topRadius = appearance.isFlatTop ? min(width * 0.1, bottomRadius) : bottomRadius
        let rect = CGRect(x: -width / 2, y: bottom - visibleHeight, width: width, height: visibleHeight)
        return Self.roundedRect(rect, topRadius: topRadius, bottomRadius: bottomRadius)
    }

    /// Always the same four arcs, so Core Animation can interpolate between any two capsules.
    private static func roundedRect(_ rect: CGRect, topRadius: CGFloat, bottomRadius: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: rect.minX + topRadius, y: rect.minY))
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.minY), tangent2End: CGPoint(x: rect.maxX, y: rect.maxY), radius: topRadius)
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.maxY), radius: bottomRadius)
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.minY), radius: bottomRadius)
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.minY), tangent2End: CGPoint(x: rect.maxX, y: rect.minY), radius: topRadius)
        path.closeSubpath()
        return path
    }
}
