import CoreGraphics

/// Turns overlays into exact pixels. Marks that float (thoughts, the worry mark, notes) live in the canvas's
/// top-left corner, the one area no species' ears, antenna, or tail ever reach; rain falls at the two edges,
/// outside the umbrella; sweat and headphones follow the head through the pose transform.
struct PetOverlayPainter {
    let species: PetType
    let transform: CGAffineTransform
    let palette: PetPalette

    func pixels(for overlay: PetOverlay) -> [PetPixelRect] {
        switch overlay {
        case .thoughtTrail(let count): thoughtTrail(count: count)
        case .worryMark: [rect(2, 1, 2, 5, palette.themeSignalRGB), rect(2, 8, 2, 2, palette.themeSignalRGB)]
        case .musicNote(let rise): musicNote(rise: rise)
        case .rain(let phase): rain(phase: phase)
        case .sweat(let fall): sweat(fall: fall)
        case .headphones: headphones()
        }
    }

    /// Smallest bubble nearest the head, largest nearest the notch.
    private func thoughtTrail(count: Int) -> [PetPixelRect] {
        let accent = palette.themeAccentRGB
        let bubbles = [rect(6, 10, 1, 1, accent), rect(3, 6, 2, 2, accent), rect(0, 1, 3, 3, accent)]
        return Array(bubbles.prefix(max(count, 0)))
    }

    /// An eighth note that climbs seven pixels and leans right halfway up.
    private func musicNote(rise: CGFloat) -> [PetPixelRect] {
        let accent = palette.themeAccentRGB
        let x = rise > 0.5 ? 2 : 1
        let y = 8 - Int((7 * min(max(rise, 0), 1)).rounded())
        return [rect(x + 2, y, 2, 1, accent), rect(x + 2, y + 1, 1, 3, accent), rect(x, y + 3, 2, 2, accent)]
    }

    /// Three drops, each two pixels tall, a third of a fall apart.
    private func rain(phase: CGFloat) -> [PetPixelRect] {
        let top = PetUmbrella.rimY
        let fallHeight = PetSpriteRenderer.groundY - top
        return [(column: 1, offset: CGFloat(0)), (column: 30, offset: 0.35), (column: 3, offset: 0.7)].map { drop in
            let progress = (phase + drop.offset).truncatingRemainder(dividingBy: 1)
            return rect(drop.column, Int((top + fallHeight * progress).rounded()), 1, 2, palette.themeWaterRGB)
        }
    }

    private func sweat(fall: CGFloat) -> [PetPixelRect] {
        let size = PetBody.size(of: species)
        let point = map(CGPoint(x: size.width * 0.3, y: -size.height * 0.84 + 3 * fall))
        return [rect(point.x, point.y, 1, 2, palette.themeWaterRGB)]
    }

    /// A band over the top of the head and a cup on each side at eye height, with their own dark edge.
    /// The head's middle falls between two pixel columns, so the right half mirrors the left around it.
    private func headphones() -> [PetPixelRect] {
        let size = PetBody.size(of: species)
        let top = map(CGPoint(x: 0, y: -size.height))
        let reach = Int((size.width / 2).rounded(.down))
        let band = palette.themeTextRGB
        let leftHalf = [
            rect(top.x - reach + 3, top.y - 1, reach - 3, 1, band),
            rect(top.x - reach + 2, top.y, 1, 1, band),
            rect(top.x - reach + 1, top.y + 1, 1, 2, band),
            rect(top.x - reach, top.y + 3, 2, 4, palette.themeAccentRGB)
        ]
        let rightHalf = leftHalf.map { rect(2 * top.x - $0.x - $0.width, $0.y, $0.width, $0.height, $0.color) }
        return (leftHalf + rightHalf).outlined(with: PetPalette.inkRGB)
    }

    private func map(_ point: CGPoint) -> (x: Int, y: Int) {
        let mapped = point.applying(transform)
        return (Int(mapped.x.rounded()), Int(mapped.y.rounded()))
    }

    private func rect(_ x: Int, _ y: Int, _ width: Int, _ height: Int, _ color: PetRGB) -> PetPixelRect {
        PetPixelRect(x: x, y: y, width: width, height: height, color: color)
    }
}
