import CoreGraphics

/// Draws the pets procedurally (original art) as 32×32 pixel art. Frames are rendered once when the pet is
/// enabled and cached by PetSpriteSheet; nothing is drawn per frame. Layers upscale them with `.nearest`.
enum PetSpriteRenderer {
    static let canvasSize: CGFloat = 32
    /// The pet stands on this line, 4 px above the bottom (y-down).
    static let groundY: CGFloat = 28

    static func render(_ species: PetType, pose: PetPose, lofi: LofiPalette) -> CGImage? {
        let pixels = Int(canvasSize)
        guard let sRGB = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: pixels * 4,
                space: sRGB, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else { return nil }
        // Flipped to y-down so the design reference's math ports unchanged; row 0 is then the top row.
        context.translateBy(x: 0, y: canvasSize)
        context.scaleBy(x: 1, y: -1)
        let palette = PetPalette(species, lofi: lofi)
        let transform = poseTransform(pose)
        drawShapes(of: species, pose: pose, pen: PetPen(context: context, palette: palette))
        guard var grid = pixelGrid(from: context, swatches: palette.swatches(for: pose)) else { return nil }
        grid.outline(with: palette.lineRGB)
        grid.paint(PetFaceDrawing.pixels(for: species, pose: pose, transform: transform))
        if let accessory = pose.accessory {
            grid.paint(PetAccessoryDrawing.pixels(for: accessory, species: species, pose: pose, transform: transform))
        }
        let painter = PetOverlayPainter(species: species, transform: transform, palette: palette)
        pose.overlays.forEach { grid.paint(painter.pixels(for: $0)) }
        return grid.makeImage()
    }

    /// Local body space to canvas: move to the feet, face the right way, lean, then squash and stretch.
    /// The pivot is the bottom-center of the body.
    static func poseTransform(_ pose: PetPose) -> CGAffineTransform {
        CGAffineTransform(translationX: pose.x, y: groundY + pose.dy)
            .scaledBy(x: pose.isFacingLeft ? -1 : 1, y: 1)
            .rotated(by: pose.rotation)
            .scaledBy(x: pose.stretchX, y: pose.stretchY)
    }

    /// The antialiased pass: props behind the pet, the body in its pose, then props in front.
    private static func drawShapes(of species: PetType, pose: PetPose, pen: PetPen) {
        pose.props.filter(\.isBehindBody).forEach { PetPropDrawing.draw($0, pen: pen) }
        pen.context.saveGState()
        pen.context.concatenate(poseTransform(pose))
        PetBodyDrawing.draw(species, pose: pose, pen: pen)
        pen.context.restoreGState()
        pose.props.filter { !$0.isBehindBody }.forEach { PetPropDrawing.draw($0, pen: pen) }
    }

    private static func pixelGrid(from context: CGContext, swatches: [PetRGB]) -> PetPixelGrid? {
        guard let data = context.data else { return nil }
        let count = context.bytesPerRow * context.height
        let bytes = Array(UnsafeBufferPointer(start: data.assumingMemoryBound(to: UInt8.self), count: count))
        return PetPixelGrid(premultipliedRGBA: bytes, width: context.width, height: context.height,
                            bytesPerRow: context.bytesPerRow, swatches: swatches)
    }
}
