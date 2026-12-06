import CoreGraphics
import Foundation

/// A run of face pixels written exactly, after the antialiased body has been snapped to the palette.
struct PetPixelRect: Equatable {
    let x: Int
    let y: Int
    let width: Int
    let height: Int
    let color: PetRGB
}

private struct PetPixelPoint: Hashable {
    let x: Int
    let y: Int
}

extension [PetPixelRect] {
    /// The same pixels with a one-pixel edge around them, so a pink bow still reads on a pink bunny.
    /// The edge comes first: painted in order, the pixels land on top of it.
    func outlined(with color: PetRGB) -> [PetPixelRect] {
        var occupied = Set<PetPixelPoint>()
        for rect in self {
            for y in rect.y..<(rect.y + rect.height) {
                for x in rect.x..<(rect.x + rect.width) {
                    occupied.insert(PetPixelPoint(x: x, y: y))
                }
            }
        }
        var edge = Set<PetPixelPoint>()
        for point in occupied {
            for (dx, dy) in [(-1, 0), (1, 0), (0, -1), (0, 1)] {
                let neighbor = PetPixelPoint(x: point.x + dx, y: point.y + dy)
                if !occupied.contains(neighbor) {
                    edge.insert(neighbor)
                }
            }
        }
        return edge.map { PetPixelRect(x: $0.x, y: $0.y, width: 1, height: 1, color: color) } + self
    }
}

/// The pixel-art pass: rows run top to bottom, nil is transparent. Pure, so the look can be tested.
struct PetPixelGrid: Equatable {
    /// Antialiased edges fainter than this disappear instead of becoming half-colored pixels.
    static let alphaThreshold: UInt8 = 120

    let width: Int
    let height: Int
    private(set) var pixels: [PetRGB?]

    init(width: Int, height: Int, pixels: [PetRGB?]) {
        self.width = width
        self.height = height
        self.pixels = pixels
    }

    /// Reads premultiplied RGBA bytes, dropping faint pixels and snapping the rest to the nearest swatch.
    init(premultipliedRGBA bytes: [UInt8], width: Int, height: Int, bytesPerRow: Int, swatches: [PetRGB]) {
        self.width = width
        self.height = height
        pixels = (0..<(width * height)).map { index in
            let offset = (index / width) * bytesPerRow + (index % width) * 4
            let alpha = bytes[offset + 3]
            guard alpha >= Self.alphaThreshold else { return nil }
            let unpremultiply = { (value: UInt8) in Int(value) * 255 / Int(alpha) }
            let red = unpremultiply(bytes[offset])
            let green = unpremultiply(bytes[offset + 1])
            let blue = unpremultiply(bytes[offset + 2])
            return swatches.min { $0.distanceSquared(red: red, green: green, blue: blue) < $1.distanceSquared(red: red, green: green, blue: blue) }
        }
    }

    subscript(x: Int, y: Int) -> PetRGB? {
        guard x >= 0, y >= 0, x < width, y < height else { return nil }
        return pixels[y * width + x]
    }

    /// Every transparent pixel touching an opaque one (4-neighbourhood) becomes the outline color.
    mutating func outline(with color: PetRGB) {
        let solid = pixels.map { $0 != nil }
        for y in 0..<height {
            for x in 0..<width where !solid[y * width + x] {
                let touchesSolid = [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)].contains { neighbor in
                    neighbor.0 >= 0 && neighbor.1 >= 0 && neighbor.0 < width && neighbor.1 < height
                        && solid[neighbor.1 * width + neighbor.0]
                }
                if touchesSolid {
                    pixels[y * width + x] = color
                }
            }
        }
    }

    mutating func paint(_ rects: [PetPixelRect]) {
        for rect in rects {
            for y in rect.y..<(rect.y + rect.height) where y >= 0 && y < height {
                for x in rect.x..<(rect.x + rect.width) where x >= 0 && x < width {
                    pixels[y * width + x] = rect.color
                }
            }
        }
    }

    func makeImage() -> CGImage? {
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        for (index, pixel) in pixels.enumerated() {
            guard let pixel else { continue }
            bytes[index * 4] = pixel.red
            bytes[index * 4 + 1] = pixel.green
            bytes[index * 4 + 2] = pixel.blue
            bytes[index * 4 + 3] = 255
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData),
              let sRGB = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
            space: sRGB, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
        )
    }
}
