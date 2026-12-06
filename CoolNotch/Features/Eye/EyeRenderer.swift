import QuartzCore

/// One animatable layer property and its value for a given appearance.
struct EyeLayerProperty {
    let layer: CALayer
    let keyPath: String
    let value: Any
}

/// Turns an appearance into layer property values. The view sets them directly (cursor following) or
/// animates a sampled list of them (expressions); a renderer returns the same properties in the same
/// order for every appearance, so the samples line up into one keyframe animation per property.
protocol EyeRenderer: AnyObject {
    var rootLayer: CALayer { get }
    /// Pixel eyes jump from frame to frame instead of gliding.
    var prefersSteppedAnimation: Bool { get }
    func layout(in bounds: CGRect, contentsScale: CGFloat)
    func properties(for appearance: EyeAppearance, side: EyeSide) -> [EyeLayerProperty]
}

/// How a Googly-family eye looks. Cat, Hearts, and Sleepy are variations of the same eyeball.
struct GooglyLook {
    enum Pupil {
        case round
        /// A tall cat slit.
        case slit
        case heart
    }

    var scleraColor: CGColor
    var pupil: Pupil
    var pupilColor: CGColor
    var highlightColor: PaletteColor
    var rimColor: CGColor
    /// The top lid never opens wider than this.
    var minimumLid: CGFloat = 0

    /// The plain eyeball: palette paper with an ink pupil.
    static func googly(_ colors: EyeColors) -> GooglyLook {
        GooglyLook(
            scleraColor: EyeColor.layerColor(colors.sclera), pupil: .round, pupilColor: EyeColor.layerColor(colors.pupil),
            highlightColor: colors.highlight, rimColor: EyeColor.layerColor(colors.rim)
        )
    }

    /// The iris takes the tint; the slit stays ink.
    static func cat(_ colors: EyeColors) -> GooglyLook {
        var look = googly(colors)
        look.scleraColor = EyeColor.layerColor(colors.tint)
        look.pupil = .slit
        return look
    }

    /// Ink hearts: the palette's accent and signal are both too pale to read as a pupil on the eyeball.
    static func hearts(_ colors: EyeColors) -> GooglyLook {
        var look = googly(colors)
        look.pupil = .heart
        return look
    }

    static func sleepy(_ colors: EyeColors) -> GooglyLook {
        var look = googly(colors)
        look.minimumLid = 0.42
        return look
    }
}

/// An eyeball with a glossy pupil, a curved top lid with a faint rim, and a bottom lid for smiles. The
/// eyeball is one flat palette color: the lofi look has no gradients.
final class GooglyEyeRenderer: EyeRenderer {
    /// The pupil's travel from the center, in eye diameters.
    private static let gazeTravel: CGFloat = 0.22

    let rootLayer = CALayer()
    let prefersSteppedAnimation = false
    private let look: GooglyLook
    private let eyeball = CALayer()
    private let pupil = CALayer()
    private let heart = CAShapeLayer()
    private let highlight = CALayer()
    private let smallHighlight = CALayer()
    private let topLid = CAShapeLayer()
    private let rim = CAShapeLayer()
    private let bottomLid = CAShapeLayer()
    private var diameter: CGFloat = 0

    init(look: GooglyLook) {
        self.look = look
        eyeball.backgroundColor = look.scleraColor
        eyeball.masksToBounds = true
        if look.pupil == .heart {
            heart.fillColor = look.pupilColor
            pupil.addSublayer(heart)
        } else {
            pupil.backgroundColor = look.pupilColor
        }
        highlight.backgroundColor = EyeColor.layerColor(look.highlightColor, alpha: 0.95)
        smallHighlight.backgroundColor = EyeColor.layerColor(look.highlightColor, alpha: 0.55)
        topLid.fillColor = EyeColor.notchBlack
        bottomLid.fillColor = EyeColor.notchBlack
        rim.fillColor = nil
        rim.strokeColor = look.rimColor
        pupil.addSublayer(highlight)
        if look.pupil == .round {
            pupil.addSublayer(smallHighlight)
        }
        topLid.addSublayer(rim)
        [pupil, topLid, bottomLid].forEach(eyeball.addSublayer)
        rootLayer.addSublayer(eyeball)
    }

    func layout(in bounds: CGRect, contentsScale: CGFloat) {
        diameter = min(bounds.width, bounds.height)
        let radius = diameter / 2
        eyeball.bounds = CGRect(x: 0, y: 0, width: diameter, height: diameter)
        eyeball.position = CGPoint(x: bounds.midX, y: bounds.midY)
        eyeball.cornerRadius = radius
        layoutPupil(radius: radius * 0.5)
        topLid.path = CGPath(ellipseIn: Self.ellipse(radiusX: radius * 1.6, radiusY: radius * 1.3), transform: nil)
        rim.path = Self.rimPath(radiusX: radius * 1.6, radiusY: radius * 1.3)
        rim.lineWidth = radius * 0.1
        bottomLid.path = CGPath(ellipseIn: Self.ellipse(radiusX: radius * 1.4, radiusY: radius * 1.25), transform: nil)
        [topLid, rim, bottomLid, heart].forEach { $0.contentsScale = contentsScale }
    }

    func properties(for appearance: EyeAppearance, side: EyeSide) -> [EyeLayerProperty] {
        let radius = diameter / 2
        let travel = diameter * Self.gazeTravel
        let lid = max(appearance.lid, look.minimumLid)
        var transform = CATransform3DMakeTranslation(0, -appearance.bob * diameter, 0)
        transform = CATransform3DScale(transform, appearance.scale * appearance.stretchX, appearance.scale * appearance.stretchY, 1)
        // The lid ellipses are positioned by their centers; y is flipped from the design's y-down math.
        let topLidY = radius + 2.3 * radius - 2 * radius * lid
        let bottomLidY = radius - 2.25 * radius + 2 * radius * appearance.lowerLid
        let showsRim = lid > 0.01 && lid < 0.98
        return [
            EyeLayerProperty(layer: eyeball, keyPath: "transform", value: NSValue(caTransform3D: transform)),
            EyeLayerProperty(layer: pupil, keyPath: "position", value: NSValue(point: CGPoint(
                x: radius + appearance.gazeX * travel,
                y: radius - appearance.gazeY * travel
            ))),
            EyeLayerProperty(layer: pupil, keyPath: "transform.scale", value: appearance.pupilScale),
            EyeLayerProperty(layer: topLid, keyPath: "position", value: NSValue(point: CGPoint(x: radius, y: topLidY))),
            EyeLayerProperty(layer: rim, keyPath: "opacity", value: showsRim ? 1 : 0),
            EyeLayerProperty(layer: bottomLid, keyPath: "position", value: NSValue(point: CGPoint(x: radius, y: bottomLidY)))
        ]
    }

    /// Round pupils carry two highlights; slits and hearts one. They move with the pupil and never rotate.
    private func layoutPupil(radius pupilRadius: CGFloat) {
        switch look.pupil {
        case .round:
            pupil.bounds = CGRect(x: 0, y: 0, width: pupilRadius * 2, height: pupilRadius * 2)
            pupil.cornerRadius = pupilRadius
            Self.place(smallHighlight, radius: pupilRadius * 0.12,
                       center: CGPoint(x: pupilRadius * 0.7, y: pupilRadius * 0.64))
        case .slit:
            pupil.bounds = CGRect(x: 0, y: 0, width: pupilRadius * 0.7, height: pupilRadius * 2.5)
            pupil.cornerRadius = pupilRadius * 0.35
        case .heart:
            let size = pupilRadius * 2.4
            pupil.bounds = CGRect(x: 0, y: 0, width: size, height: size)
            heart.frame = pupil.bounds
            heart.path = Self.heartPath(in: pupil.bounds)
        }
        let bounds = pupil.bounds
        Self.place(highlight, radius: min(bounds.width, bounds.height) * 0.15,
                   center: CGPoint(x: bounds.width * 0.66, y: bounds.height * 0.7))
    }

    /// A heart in layer coordinates (y-up): two lobes on top, the point at the bottom.
    private static func heartPath(in rect: CGRect) -> CGPath {
        let path = CGMutablePath()
        let width = rect.width
        let height = rect.height
        path.move(to: CGPoint(x: width / 2, y: height * 0.08))
        path.addCurve(to: CGPoint(x: 0, y: height * 0.68), control1: CGPoint(x: width * 0.2, y: height * 0.3),
                      control2: CGPoint(x: 0, y: height * 0.45))
        path.addArc(center: CGPoint(x: width * 0.25, y: height * 0.7), radius: width * 0.25,
                    startAngle: .pi, endAngle: 0, clockwise: true)
        path.addArc(center: CGPoint(x: width * 0.75, y: height * 0.7), radius: width * 0.25,
                    startAngle: .pi, endAngle: 0, clockwise: true)
        path.addCurve(to: CGPoint(x: width / 2, y: height * 0.08), control1: CGPoint(x: width, y: height * 0.45),
                      control2: CGPoint(x: width * 0.8, y: height * 0.3))
        path.closeSubpath()
        return path
    }

    private static func place(_ dot: CALayer, radius: CGFloat, center: CGPoint) {
        dot.bounds = CGRect(x: 0, y: 0, width: radius * 2, height: radius * 2)
        dot.cornerRadius = radius
        dot.position = center
    }

    private static func ellipse(radiusX: CGFloat, radiusY: CGFloat) -> CGRect {
        CGRect(x: -radiusX, y: -radiusY, width: radiusX * 2, height: radiusY * 2)
    }

    /// The lower arc of the lid (0.15π to 0.85π below the center), as a thin highlight along its edge.
    private static func rimPath(radiusX: CGFloat, radiusY: CGFloat) -> CGPath {
        let path = CGMutablePath()
        let steps = 16
        for step in 0...steps {
            let angle = -(0.15 + 0.7 * CGFloat(step) / CGFloat(steps)) * .pi
            let point = CGPoint(x: radiusX * cos(angle), y: radiusY * sin(angle))
            if step == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        return path
    }
}
