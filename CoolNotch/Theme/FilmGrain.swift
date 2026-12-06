import SwiftUI

/// Film grain is the texture that ties every palette to the lofi look. It is one small noise tile,
/// generated once and tiled by the GPU: a static image, so it costs nothing after the first frame.
enum FilmGrain {
    static let tile: CGImage? = makeTile(side: 128)

    /// A fixed seed keeps the grain identical between launches, so the panel never looks "re-rolled".
    private static func makeTile(side: Int) -> CGImage? {
        var state: UInt64 = 0x5DEE_CE66_D
        var pixels = [UInt8](repeating: 0, count: side * side)
        for index in pixels.indices {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            pixels[index] = UInt8(truncatingIfNeeded: state >> 56)
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(
            width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: side,
            space: CGColorSpaceCreateDeviceGray(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
        )
    }
}

struct FilmGrainOverlay: View {
    var body: some View {
        if let tile = FilmGrain.tile {
            Image(decorative: tile, scale: 2)
                .resizable(resizingMode: .tile)
                .opacity(0.07)
                .blendMode(.overlay)
                .allowsHitTesting(false)
        }
    }
}
