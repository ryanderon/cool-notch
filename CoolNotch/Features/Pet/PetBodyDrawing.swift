import CoreGraphics

enum PetBody {
    static func size(of species: PetType) -> CGSize {
        switch species {
        case .cat, .dog: CGSize(width: 18, height: 15)
        case .blob: CGSize(width: 20, height: 16)
        case .bunny: CGSize(width: 16, height: 14)
        case .duck: CGSize(width: 17, height: 15)
        case .mouse: CGSize(width: 18, height: 15)
        }
    }
}

/// Silhouettes for each species, ported from the design reference. Local coordinates: the origin is the
/// body's bottom-center and y points down, so everything above the ground is negative.
enum PetBodyDrawing {
    static func draw(_ species: PetType, pose: PetPose, pen: PetPen) {
        switch species {
        case .cat: drawCat(pose, pen: pen)
        case .dog: drawDog(pose, pen: pen)
        case .blob: drawBlob(pose, pen: pen)
        case .bunny: drawBunny(pose, pen: pen)
        case .duck: drawDuck(pose, pen: pen)
        case .mouse: drawMouse(pose, pen: pen)
        }
    }

    private static func drawCat(_ pose: PetPose, pen: PetPen) {
        let size = PetBody.size(of: .cat)
        let palette = pen.palette
        pen.transformed(translation: CGPoint(x: size.width / 2 - 2, y: -4), rotation: pose.tail) {
            pen.strokeCurve(from: .zero, control: CGPoint(x: 8, y: -size.height / 2 + 4),
                            to: CGPoint(x: 5, y: -size.height + 3), width: 2.2, color: palette.accent)
        }
        for side in [CGFloat(-1), 1] {
            pen.transformed(translation: CGPoint(x: side * (size.width / 2 - 3), y: -size.height + 3), rotation: side * pose.ear) {
                pen.fillTriangle([CGPoint(x: -3, y: 0.5), CGPoint(x: side, y: -7), CGPoint(x: 3, y: 0.5)], color: palette.body)
                pen.fillTriangle([CGPoint(x: -1.5, y: -0.3), CGPoint(x: side * 0.7, y: -4.6), CGPoint(x: 1.5, y: -0.3)],
                                 color: palette.inner)
            }
        }
        pen.fillBody(size: size, color: palette.body)
        pen.fillEllipse(center: CGPoint(x: 0, y: -3.4), radii: CGSize(width: 4.6, height: 2.8), color: palette.belly)
        pen.fillFeet(pose, color: palette.accent)
    }

    private static func drawDog(_ pose: PetPose, pen: PetPen) {
        let size = PetBody.size(of: .dog)
        let palette = pen.palette
        pen.transformed(translation: CGPoint(x: size.width / 2 - 1, y: -5), rotation: -pose.tail * 1.4) {
            pen.strokeLine(from: .zero, to: CGPoint(x: 4, y: -4), width: 2.2, color: palette.accent)
        }
        pen.fillBody(size: size, color: palette.body)
        pen.fillEllipse(center: CGPoint(x: 0, y: -3.2), radii: CGSize(width: 4.6, height: 2.6), color: palette.belly)
        pen.fillFeet(pose, color: palette.accent)
        for side in [CGFloat(-1), 1] {
            pen.transformed(translation: CGPoint(x: side * (size.width / 2 - 1.2), y: -size.height + 1.5),
                            rotation: side * (0.2 + pose.ear)) {
                pen.fillEllipse(center: CGPoint(x: 0, y: 4.2), radii: CGSize(width: 2.5, height: 4.6), color: palette.accent)
            }
        }
        pen.fillEllipse(center: CGPoint(x: 0, y: -5.4), radii: CGSize(width: 4, height: 2.5), color: palette.belly)
        pen.fillEllipse(center: CGPoint(x: 0, y: -7.1), radii: CGSize(width: 1.3, height: 0.95), color: PetPalette.ink)
    }

    private static func drawBlob(_ pose: PetPose, pen: PetPen) {
        let size = PetBody.size(of: .blob)
        let palette = pen.palette
        pen.transformed(translation: CGPoint(x: 0, y: -size.height + 1), rotation: pose.ear * 1.5) {
            pen.strokeCurve(from: .zero, control: CGPoint(x: -1, y: -5), to: CGPoint(x: 3, y: -6),
                            width: 1.4, color: palette.accent)
            pen.fillEllipse(center: CGPoint(x: 3.3, y: -6.3), radii: CGSize(width: 1.6, height: 1.6), color: palette.accent)
        }
        let body = CGRect(x: -size.width / 2, y: -size.height, width: size.width, height: size.height)
        pen.fill(PetShapes.jelly(in: body), color: palette.body)
        pen.fillEllipse(center: CGPoint(x: 0, y: -3.2), radii: CGSize(width: 4.8, height: 2.6), color: palette.belly)
        pen.transformed(translation: CGPoint(x: -5.2, y: -size.height + 4), rotation: -0.6) {
            pen.fillEllipse(center: .zero, radii: CGSize(width: 1.8, height: 1.1), color: palette.belly)
        }
    }

    private static func drawBunny(_ pose: PetPose, pen: PetPen) {
        let size = PetBody.size(of: .bunny)
        let palette = pen.palette
        pen.fillEllipse(center: CGPoint(x: size.width / 2 - 0.2, y: -3.2), radii: CGSize(width: 2.7, height: 2.7), color: PetPalette.white)
        for side in [CGFloat(-1), 1] {
            pen.transformed(translation: CGPoint(x: side * 3.2, y: -size.height + 2), rotation: side * (0.12 + pose.ear)) {
                pen.fillEllipse(center: CGPoint(x: 0, y: -5.4), radii: CGSize(width: 2.4, height: 5.8), color: palette.body)
                pen.fillEllipse(center: CGPoint(x: 0, y: -5.1), radii: CGSize(width: 1.1, height: 4), color: palette.inner)
            }
        }
        pen.fillBody(size: size, color: palette.body)
        pen.fillEllipse(center: CGPoint(x: 0, y: -3.2), radii: CGSize(width: 4.2, height: 2.6), color: palette.belly)
        pen.fillFeet(pose, color: palette.accent)
    }

    private static func drawDuck(_ pose: PetPose, pen: PetPen) {
        let size = PetBody.size(of: .duck)
        let palette = pen.palette
        pen.transformed(translation: CGPoint(x: 0, y: -size.height + 0.6), rotation: pose.ear) {
            pen.strokeCurve(from: .zero, control: CGPoint(x: 0.4, y: -3), to: CGPoint(x: 2.6, y: -3.3),
                            width: 1.7, color: palette.body)
        }
        pen.fillBody(size: size, color: palette.body)
        pen.fillEllipse(center: CGPoint(x: 0, y: -3.4), radii: CGSize(width: 5, height: 2.9), color: palette.belly)
        pen.fillFeet(pose, color: palette.accent)
        pen.transformed(translation: CGPoint(x: 5.4, y: -6.6), rotation: -0.35 + pose.wing) {
            pen.fillEllipse(center: .zero, radii: CGSize(width: 3.6, height: 2.3), color: palette.inner)
        }
        drawBeak(isOpen: pose.mouth == .open, color: palette.accent, pen: pen)
    }

    /// The app icon's creature: a dark body whose two ears leave a notch-shaped gap between them. No belly.
    private static func drawMouse(_ pose: PetPose, pen: PetPen) {
        let size = PetBody.size(of: .mouse)
        let palette = pen.palette
        let top = -size.height
        pen.transformed(translation: CGPoint(x: size.width / 2 - 1.5, y: -2.5), rotation: pose.tail * 0.8) {
            let tail = CGMutablePath()
            tail.move(to: .zero)
            tail.addCurve(to: CGPoint(x: 4, y: -8), control1: CGPoint(x: 5, y: 1), control2: CGPoint(x: 7, y: -5))
            pen.stroke(tail, width: 1.2, color: palette.inner)
        }
        let body = CGRect(x: -size.width / 2, y: top + 4, width: size.width, height: size.height - 4)
        pen.fill(PetShapes.roundedRect(body, radii: PetShapes.CornerRadii(bottomRight: 4, bottomLeft: 4)), color: palette.body)
        for side in [CGFloat(-1), 1] {
            pen.transformed(translation: CGPoint(x: side * 6.25, y: top + 5), rotation: side * pose.ear * 0.6) {
                // The outer top corner is round like the icon's ear; the inner one is almost square.
                let radii = side < 0 ? PetShapes.CornerRadii(topLeft: 5, topRight: 1.2) : PetShapes.CornerRadii(topLeft: 1.2, topRight: 5)
                let ear = CGRect(x: -2.75, y: -5, width: 5.5, height: 6.5)
                pen.fill(PetShapes.roundedRect(ear, radii: radii), color: palette.body)
            }
        }
        pen.fillFeet(pose, color: palette.accent)
    }

    /// The duck's beak is its mouth: open, it splits around a dark slit.
    private static func drawBeak(isOpen: Bool, color accent: CGColor, pen: PetPen) {
        let beakY = -PetBody.size(of: .duck).height * 0.36
        guard isOpen else {
            pen.fillEllipse(center: CGPoint(x: 0, y: beakY), radii: CGSize(width: 3.4, height: 1.6), color: accent)
            return
        }
        pen.fillEllipse(center: CGPoint(x: 0, y: beakY - 0.9), radii: CGSize(width: 3.4, height: 1.2), color: accent)
        pen.fillEllipse(center: CGPoint(x: 0, y: beakY + 0.3), radii: CGSize(width: 2.2, height: 0.8), color: PetPalette.ink)
        pen.fillEllipse(center: CGPoint(x: 0, y: beakY + 1.3), radii: CGSize(width: 2.8, height: 1), color: accent)
    }
}

/// Small drawing verbs over a CGContext, matching the canvas calls in the design reference.
struct PetPen {
    let context: CGContext
    let palette: PetPalette

    func fillBody(size: CGSize, color: CGColor) {
        fillEllipse(center: CGPoint(x: 0, y: -size.height / 2), radii: CGSize(width: size.width / 2, height: size.height / 2),
                    color: color)
    }

    /// Every species except the blob stands on two feet.
    func fillFeet(_ pose: PetPose, color: CGColor) {
        for (index, side) in [CGFloat(-1), 1].enumerated() {
            let center = CGPoint(x: side * 4.2 + pose.steps[index], y: -0.9 - pose.lifts[index])
            fillEllipse(center: center, radii: CGSize(width: 2.6, height: 1.5), color: color)
        }
    }

    func fillEllipse(center: CGPoint, radii: CGSize, color: CGColor) {
        context.setFillColor(color)
        context.fillEllipse(in: CGRect(x: center.x - radii.width, y: center.y - radii.height,
                                       width: radii.width * 2, height: radii.height * 2))
    }

    func fillTriangle(_ points: [CGPoint], color: CGColor) {
        let path = CGMutablePath()
        path.addLines(between: points)
        path.closeSubpath()
        fill(path, color: color)
    }

    func fill(_ path: CGPath, color: CGColor) {
        context.setFillColor(color)
        context.addPath(path)
        context.fillPath()
    }

    func strokeLine(from start: CGPoint, to end: CGPoint, width: CGFloat, color: CGColor) {
        let path = CGMutablePath()
        path.move(to: start)
        path.addLine(to: end)
        stroke(path, width: width, color: color)
    }

    func strokeCurve(from start: CGPoint, control: CGPoint, to end: CGPoint, width: CGFloat, color: CGColor) {
        let path = CGMutablePath()
        path.move(to: start)
        path.addQuadCurve(to: end, control: control)
        stroke(path, width: width, color: color)
    }

    func stroke(_ path: CGPath, width: CGFloat, color: CGColor) {
        context.setStrokeColor(color)
        context.setLineWidth(width)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.addPath(path)
        context.strokePath()
    }

    /// Draws `drawing` translated to `translation` and rotated around it, then restores the context.
    func transformed(translation: CGPoint, rotation: CGFloat, _ drawing: () -> Void) {
        context.saveGState()
        context.translateBy(x: translation.x, y: translation.y)
        context.rotate(by: rotation)
        drawing()
        context.restoreGState()
    }
}

enum PetShapes {
    struct CornerRadii {
        var topLeft: CGFloat = 0
        var topRight: CGFloat = 0
        var bottomRight: CGFloat = 0
        var bottomLeft: CGFloat = 0
    }

    /// A rectangle with its own radius per corner, in y-down space (top is `minY`).
    static func roundedRect(_ rect: CGRect, radii: CornerRadii) -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: rect.minX + radii.topLeft, y: rect.minY))
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.minY), tangent2End: CGPoint(x: rect.maxX, y: rect.maxY),
                    radius: radii.topRight)
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.maxY),
                    radius: radii.bottomRight)
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.minY),
                    radius: radii.bottomLeft)
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.minY), tangent2End: CGPoint(x: rect.maxX, y: rect.minY),
                    radius: radii.topLeft)
        path.closeSubpath()
        return path
    }

    /// A rounded rectangle with a domed top (radii 10×9) and a flatter base (7×4), so the blob sits flat.
    static func jelly(in rect: CGRect) -> CGPath {
        let top = CGSize(width: 10, height: 9)
        let bottom = CGSize(width: 7, height: 4)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: rect.minX + top.width, y: rect.minY))
        addCorner(to: path, center: CGPoint(x: rect.maxX - top.width, y: rect.minY + top.height), radii: top, startAngle: -.pi / 2)
        addCorner(to: path, center: CGPoint(x: rect.maxX - bottom.width, y: rect.maxY - bottom.height), radii: bottom, startAngle: 0)
        addCorner(to: path, center: CGPoint(x: rect.minX + bottom.width, y: rect.maxY - bottom.height), radii: bottom, startAngle: .pi / 2)
        addCorner(to: path, center: CGPoint(x: rect.minX + top.width, y: rect.minY + top.height), radii: top, startAngle: .pi)
        path.closeSubpath()
        return path
    }

    /// A quarter of an ellipse, clockwise on screen (y-down), joined to the path with a straight edge.
    private static func addCorner(to path: CGMutablePath, center: CGPoint, radii: CGSize, startAngle: CGFloat) {
        let transform = CGAffineTransform(translationX: center.x, y: center.y).scaledBy(x: radii.width, y: radii.height)
        path.addRelativeArc(center: .zero, radius: 1, startAngle: startAngle, delta: .pi / 2, transform: transform)
    }
}
