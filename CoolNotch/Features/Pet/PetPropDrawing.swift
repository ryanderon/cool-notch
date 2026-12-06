import CoreGraphics

/// Props around the pet (bowl, crumbs, hearts, ball, tear, sleep marks, alert, umbrella), in canvas
/// coordinates. The pen carries the palette, so the things the pet holds follow the lofi theme.
enum PetPropDrawing {
    static func draw(_ prop: PetProp, pen: PetPen) {
        let palette = pen.palette
        switch prop {
        case .bowl(let point): drawBowl(at: point, pen: pen)
        case .crumb(let point):
            pen.fillEllipse(center: point, radii: CGSize(width: 1, height: 1), color: PetPalette.food)
        case .heart(let point, let scale): drawHeart(at: point, scale: scale, pen: pen)
        case .ball(let point): drawBall(at: point, pen: pen)
        case .tear(let point, let opacity):
            pen.context.setAlpha(opacity)
            pen.fillEllipse(center: point, radii: CGSize(width: 0.95, height: 1.35), color: palette.themeWater)
            pen.context.setAlpha(1)
        case .sleepMarks(let point): drawSleepMarks(near: point, pen: pen)
        case .alert(let point):
            let bar = CGRect(x: point.x, y: point.y - 6, width: 1.4, height: 4)
            pen.fill(CGPath(rect: bar, transform: nil), color: palette.themeText)
            pen.fillEllipse(center: CGPoint(x: point.x + 0.7, y: point.y - 0.8), radii: CGSize(width: 0.8, height: 0.8),
                            color: palette.themeText)
        case .umbrella: drawUmbrella(pen: pen)
        }
    }

    private static func drawBowl(at point: CGPoint, pen: PetPen) {
        pen.fillEllipse(center: CGPoint(x: point.x - 1.8, y: point.y - 3.4), radii: CGSize(width: 1.7, height: 1.3), color: PetPalette.food)
        pen.fillEllipse(center: CGPoint(x: point.x + 1.2, y: point.y - 3.6), radii: CGSize(width: 1.8, height: 1.3), color: PetPalette.food)
        let bowl = CGMutablePath()
        bowl.move(to: CGPoint(x: point.x - 4.8, y: point.y - 3))
        bowl.addLine(to: CGPoint(x: point.x + 4.8, y: point.y - 3))
        bowl.addQuadCurve(to: CGPoint(x: point.x + 2.5, y: point.y), control: CGPoint(x: point.x + 4.2, y: point.y))
        bowl.addLine(to: CGPoint(x: point.x - 2.5, y: point.y))
        bowl.addQuadCurve(to: CGPoint(x: point.x - 4.8, y: point.y - 3), control: CGPoint(x: point.x - 4.2, y: point.y))
        pen.fill(bowl, color: pen.palette.themeAccent)
    }

    private static func drawHeart(at point: CGPoint, scale: CGFloat, pen: PetPen) {
        let lobe = CGSize(width: 1.35 * scale, height: 1.35 * scale)
        pen.fillEllipse(center: CGPoint(x: point.x - 1.1 * scale, y: point.y), radii: lobe, color: PetPalette.heart)
        pen.fillEllipse(center: CGPoint(x: point.x + 1.1 * scale, y: point.y), radii: lobe, color: PetPalette.heart)
        pen.fillTriangle([
            CGPoint(x: point.x - 2.4 * scale, y: point.y + 0.4 * scale),
            CGPoint(x: point.x + 2.4 * scale, y: point.y + 0.4 * scale),
            CGPoint(x: point.x, y: point.y + 3 * scale)
        ], color: PetPalette.heart)
    }

    private static func drawBall(at point: CGPoint, pen: PetPen) {
        pen.fillEllipse(center: point, radii: CGSize(width: 2.6, height: 2.6), color: pen.palette.themeSignal)
        pen.strokeCurve(from: CGPoint(x: point.x - 2.3, y: point.y - 0.7), control: CGPoint(x: point.x, y: point.y + 0.7),
                        to: CGPoint(x: point.x + 2.3, y: point.y - 0.7), width: 0.9, color: PetPalette.white)
    }

    /// Two small z's rising up and to the right.
    private static func drawSleepMarks(near origin: CGPoint, pen: PetPen) {
        for (index, size) in [CGFloat(3), 2.2].enumerated() {
            let corner = CGPoint(x: origin.x + CGFloat(index) * 3.2, y: origin.y - CGFloat(index) * 3.5)
            let mark = CGMutablePath()
            mark.addLines(between: [
                CGPoint(x: corner.x, y: corner.y - size),
                CGPoint(x: corner.x + size, y: corner.y - size),
                CGPoint(x: corner.x, y: corner.y),
                CGPoint(x: corner.x + size, y: corner.y)
            ])
            pen.stroke(mark, width: 1.1, color: pen.palette.themeText)
        }
    }

    /// A dome across the top of the canvas, high enough to clear the tallest ears, on a straight handle.
    /// It is drawn before the body, so the handle only shows between the dome and the head.
    private static func drawUmbrella(pen: PetPen) {
        let center = PetSpriteRenderer.canvasSize / 2
        // Half a pixel off the middle, so the one-pixel handle fills one column instead of fading over two.
        let handleX = center + 0.5
        pen.strokeLine(from: CGPoint(x: handleX, y: PetUmbrella.rimY), to: CGPoint(x: handleX, y: PetSpriteRenderer.groundY - 6),
                       width: 1, color: pen.palette.themeText)
        let dome = CGMutablePath()
        dome.move(to: CGPoint(x: center - PetUmbrella.halfWidth, y: PetUmbrella.rimY))
        dome.addQuadCurve(to: CGPoint(x: center + PetUmbrella.halfWidth, y: PetUmbrella.rimY),
                          control: CGPoint(x: center, y: PetUmbrella.rimY - 2 * PetUmbrella.height))
        dome.closeSubpath()
        pen.fill(dome, color: pen.palette.themeAccent)
    }
}

/// Where the umbrella sits on the canvas; rain falls from its rim, outside its width.
enum PetUmbrella {
    static let rimY: CGFloat = 6
    static let height: CGFloat = 5
    static let halfWidth: CGFloat = 11
}
