import QuartzCore

/// Blocky eyes that match the pixel-art pet: a square eyeball, a square pupil with one highlight pixel,
/// and lids that close in whole "pixels". Everything snaps to an 8×8 grid and animates in steps.
final class PixelEyeRenderer: EyeRenderer {
    private static let gridSize: CGFloat = 8
    /// The pupil's travel from the center, in eye diameters.
    private static let gazeTravel: CGFloat = 0.22

    let rootLayer = CALayer()
    let prefersSteppedAnimation = true
    private let eyeball = CALayer()
    private let pupil = CALayer()
    private let highlight = CALayer()
    private let topLid = CALayer()
    private let bottomLid = CALayer()
    private var diameter: CGFloat = 0

    init(colors: EyeColors) {
        eyeball.backgroundColor = EyeColor.layerColor(colors.sclera)
        eyeball.masksToBounds = true
        pupil.backgroundColor = EyeColor.layerColor(colors.pupil)
        highlight.backgroundColor = EyeColor.layerColor(colors.highlight)
        topLid.backgroundColor = EyeColor.notchBlack
        bottomLid.backgroundColor = EyeColor.notchBlack
        topLid.anchorPoint = CGPoint(x: 0.5, y: 1)
        bottomLid.anchorPoint = CGPoint(x: 0.5, y: 0)
        pupil.addSublayer(highlight)
        [pupil, topLid, bottomLid].forEach(eyeball.addSublayer)
        rootLayer.addSublayer(eyeball)
        // Sharp edges: no smoothing between "pixels".
        [eyeball, pupil, highlight, topLid, bottomLid].forEach { $0.edgeAntialiasingMask = [] }
    }

    private var cell: CGFloat { diameter / Self.gridSize }

    func layout(in bounds: CGRect, contentsScale: CGFloat) {
        diameter = (min(bounds.width, bounds.height) / Self.gridSize).rounded(.down) * Self.gridSize
        eyeball.bounds = CGRect(x: 0, y: 0, width: diameter, height: diameter)
        eyeball.position = CGPoint(x: bounds.midX.rounded(), y: bounds.midY.rounded())
        pupil.bounds = CGRect(x: 0, y: 0, width: cell * 3, height: cell * 3)
        highlight.frame = CGRect(x: cell * 2, y: cell * 2, width: cell, height: cell)
        topLid.bounds = CGRect(x: 0, y: 0, width: diameter, height: 0)
        bottomLid.bounds = CGRect(x: 0, y: 0, width: diameter, height: 0)
        topLid.position = CGPoint(x: diameter / 2, y: diameter)
        bottomLid.position = CGPoint(x: diameter / 2, y: 0)
    }

    func properties(for appearance: EyeAppearance, side: EyeSide) -> [EyeLayerProperty] {
        let travel = diameter * Self.gazeTravel
        let center = CGPoint(
            x: snapped(diameter / 2 + appearance.gazeX * travel),
            y: snapped(diameter / 2 - (appearance.gazeY + appearance.bob) * travel)
        )
        let scale = snapped(diameter * appearance.scale * min(appearance.stretchX, appearance.stretchY)) / max(diameter, 1)
        return [
            EyeLayerProperty(layer: eyeball, keyPath: "transform.scale", value: scale),
            EyeLayerProperty(layer: pupil, keyPath: "position", value: NSValue(point: center)),
            EyeLayerProperty(layer: pupil, keyPath: "transform.scale", value: appearance.pupilScale < 0.8 ? 0.5 : 1),
            EyeLayerProperty(layer: topLid, keyPath: "bounds.size.height", value: snapped(diameter * appearance.lid)),
            EyeLayerProperty(layer: bottomLid, keyPath: "bounds.size.height", value: snapped(diameter * appearance.lowerLid))
        ]
    }

    private func snapped(_ value: CGFloat) -> CGFloat {
        guard cell > 0 else { return value }
        return (value / cell).rounded() * cell
    }
}
