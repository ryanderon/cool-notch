import CoreGraphics

/// Rendered frames for one pet type under one lofi palette, sampled at 12 fps and rendered on first use.
/// Exists only while the pet is enabled; dropping it releases every bitmap (32×32, 4 KB each). A palette
/// change replaces the whole sheet, so the pet is redrawn in the new colors.
final class PetSpriteSheet {
    let type: PetType
    let lofi: LofiPalette
    private var cache: [PetAnimation: [CGImage]] = [:]
    /// Only the current outfit is cached; changing it drops the old frames.
    private var cachedAccessory: PetAccessory?

    init(type: PetType, lofi: LofiPalette) {
        self.type = type
        self.lofi = lofi
    }

    func frames(for animation: PetAnimation, wearing accessory: PetAccessory?) -> [CGImage] {
        if accessory != cachedAccessory {
            cache = [:]
            cachedAccessory = accessory
        }
        if let cached = cache[animation] { return cached }
        let frames = (0..<animation.frameCount).compactMap { index in
            var pose = animation.pose(at: Double(index) / PetAnimation.framesPerSecond, species: type)
            pose.accessory = accessory
            return PetSpriteRenderer.render(type, pose: pose, lofi: lofi)
        }
        cache[animation] = frames
        return frames
    }
}
