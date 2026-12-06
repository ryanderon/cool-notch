import CoreGraphics

/// The face is written pixel by pixel after the pixel pass, so eyes and mouth stay crisp at 32×32.
/// Anchors are in the body's local space and mapped through the pose transform to canvas pixels.
enum PetFaceDrawing {
    /// Where one eye lands in canvas pixels, and whether it is on the viewer's left.
    private struct EyeSpot {
        let x: Int
        let y: Int
        let isLeft: Bool
    }

    /// How many pixels the eyes move per unit of `PetPose.look`.
    static let lookTravel: CGFloat = 0.6

    static func pixels(for species: PetType, pose: PetPose, transform: CGAffineTransform) -> [PetPixelRect] {
        let height = PetBody.size(of: species).height
        let eyeY = -height * 0.58
        let eyeX: CGFloat = species == .duck ? 4.2 : 3.6
        let map = { (point: CGPoint) -> (x: Int, y: Int) in
            let mapped = point.applying(transform)
            return (Int(mapped.x.rounded()), Int(mapped.y.rounded()))
        }
        let faceCenterX = map(CGPoint(x: 0, y: eyeY)).x
        // The mouse's body is dark, so its face is drawn light.
        let isMouse = species == .mouse
        var rects: [PetPixelRect] = []
        var eyeCenters: [(x: Int, y: Int)] = []
        for side in [CGFloat(-1), 1] {
            let eye = map(CGPoint(x: side * eyeX + pose.look.dx * lookTravel, y: eyeY + pose.look.dy * lookTravel))
            eyeCenters.append(eye)
            let spot = EyeSpot(x: eye.x, y: eye.y, isLeft: eye.x < faceCenterX)
            rects += isMouse ? lightEyePixels(pose.eyes, at: spot) : eyePixels(pose.eyes, at: spot, color: PetPalette.inkRGB)
            if pose.blush > 0.5 {
                let blush = map(CGPoint(x: side * 6.3, y: eyeY + 2.8))
                rects.append(PetPixelRect(x: blush.x - 1, y: blush.y, width: 2, height: 1, color: PetPalette.blushRGB))
            }
        }
        // The duck's beak is drawn with the body and doubles as its mouth; the mouse only shows one when it
        // eats or frowns, like the icon.
        if species != .duck && !(isMouse && pose.mouth == .smile) {
            let mouth = map(CGPoint(x: 0, y: species == .dog ? -height * 0.22 : -height * 0.36))
            rects += mouthPixels(pose.mouth, x: mouth.x, y: mouth.y).map { isMouse ? recolored($0, PetPalette.whiteRGB) : $0 }
        }
        if pose.accessory == .glasses, eyeCenters.count == 2 {
            rects += PetAccessoryDrawing.glassesPixels(leftEye: eyeCenters[0], rightEye: eyeCenters[1])
                // The mouse's eyes are already white, so white frames would merge with them.
                .map { isMouse ? recolored($0, PetPalette.goldRGB) : $0 }
        }
        return rects
    }

    private static func eyePixels(_ eyes: PetPose.Eyes, at spot: EyeSpot, color: PetRGB) -> [PetPixelRect] {
        let (x, y) = (spot.x, spot.y)
        switch eyes {
        case .open:
            return [rect(x - 1, y - 1, 2, 3, color), rect(x, y - 1, 1, 1, PetPalette.whiteRGB)]
        case .wide:
            return [rect(x - 1, y - 1, 3, 3, color), rect(x + 1, y - 1, 1, 1, PetPalette.whiteRGB)]
        case .closed:
            return [rect(x - 1, y + 1, 3, 1, color)]
        case .happy:
            return [rect(x - 1, y + 1, 1, 1, color), rect(x, y, 1, 1, color), rect(x + 1, y + 1, 1, 1, color)]
        case .sad:
            // The brow slants down toward the outside of the face.
            let brow = spot.isLeft
                ? [rect(x - 1, y - 2, 1, 1, color), rect(x, y - 3, 1, 1, color)]
                : [rect(x, y - 2, 1, 1, color), rect(x - 1, y - 3, 1, 1, color)]
            return [rect(x - 1, y, 2, 2, color)] + brow
        }
    }

    /// Big round white eyes with dark pupils, like the app icon's creature.
    private static func lightEyePixels(_ eyes: PetPose.Eyes, at spot: EyeSpot) -> [PetPixelRect] {
        let (x, y) = (spot.x, spot.y)
        let white = PetPalette.whiteRGB
        switch eyes {
        case .open:
            return [rect(x, y - 2, 2, 1, white), rect(x - 1, y - 1, 4, 2, white), rect(x, y + 1, 2, 1, white),
                    rect(x, y - 1, 2, 2, PetPalette.pupilRGB), rect(x + 1, y - 1, 1, 1, PetPalette.glintRGB)]
        case .wide:
            return [rect(x - 1, y - 2, 4, 4, white), rect(x, y - 1, 2, 2, PetPalette.pupilRGB)]
        case .sad:
            return eyePixels(.sad, at: spot, color: white) + [rect(x, y + 1, 1, 1, PetPalette.inkRGB)]
        case .closed, .happy:
            return eyePixels(eyes, at: spot, color: white)
        }
    }

    private static func recolored(_ pixel: PetPixelRect, _ color: PetRGB) -> PetPixelRect {
        PetPixelRect(x: pixel.x, y: pixel.y, width: pixel.width, height: pixel.height, color: color)
    }

    private static func mouthPixels(_ mouth: PetPose.Mouth, x: Int, y: Int) -> [PetPixelRect] {
        let ink = PetPalette.inkRGB
        switch mouth {
        case .open: return [rect(x - 1, y, 2, 2, ink)]
        case .frown: return [rect(x - 1, y + 1, 1, 1, ink), rect(x, y, 1, 1, ink), rect(x + 1, y + 1, 1, 1, ink)]
        case .smile: return [rect(x - 1, y, 1, 1, ink), rect(x, y + 1, 1, 1, ink), rect(x + 1, y, 1, 1, ink)]
        }
    }

    private static func rect(_ x: Int, _ y: Int, _ width: Int, _ height: Int, _ color: PetRGB) -> PetPixelRect {
        PetPixelRect(x: x, y: y, width: width, height: height, color: color)
    }
}
