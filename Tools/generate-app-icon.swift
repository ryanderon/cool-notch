#!/usr/bin/env swift
// Renders the CoolNotch app icon into AppIcon.appiconset at every macOS size: the "Kuping" creature
// (design 2a) on frosted glass, white at the top and freeze blue only toward the bottom.
// Usage: swift Tools/generate-app-icon.swift CoolNotch/Assets.xcassets/AppIcon.appiconset [--dark]
// Drawing uses a flipped (y-down) 1024 canvas so coordinates match the HTML design reference.

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let canvas: CGFloat = 1024
let sRGB = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

func color(_ hex: UInt32, alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func gradient(_ colors: [CGColor], _ locations: [CGFloat]? = nil) -> CGGradient? {
    CGGradient(colorsSpace: sRGB, colors: colors as CFArray, locations: locations)
}

/// macOS icon body: superellipse (n = 5) inscribed in the 824pt grid square.
func squirclePath() -> CGPath {
    let path = CGMutablePath(), steps = 160, a: CGFloat = 412, n: CGFloat = 5
    for i in 0...steps {
        let t = CGFloat(i) / CGFloat(steps) * 2 * .pi, c = cos(t), s = sin(t)
        let x = 512 + a * (c < 0 ? -1 : 1) * pow(abs(c), 2 / n)
        let y = 512 + a * (s < 0 ? -1 : 1) * pow(abs(s), 2 / n)
        i == 0 ? path.move(to: CGPoint(x: x, y: y)) : path.addLine(to: CGPoint(x: x, y: y))
    }
    path.closeSubpath()
    return path
}

/// The notch silhouette (y-down): flat top, outward ears, rounded bottom corners.
func notchPath(centerX: CGFloat, top: CGFloat, width: CGFloat, height: CGFloat, ear: CGFloat, bottom: CGFloat) -> CGPath {
    let l = centerX - width / 2, r = centerX + width / 2, p = CGMutablePath()
    p.move(to: CGPoint(x: l - ear, y: top))
    p.addQuadCurve(to: CGPoint(x: l, y: top + ear), control: CGPoint(x: l, y: top))
    p.addLine(to: CGPoint(x: l, y: top + height - bottom))
    p.addQuadCurve(to: CGPoint(x: l + bottom, y: top + height), control: CGPoint(x: l, y: top + height))
    p.addLine(to: CGPoint(x: r - bottom, y: top + height))
    p.addQuadCurve(to: CGPoint(x: r, y: top + height - bottom), control: CGPoint(x: r, y: top + height))
    p.addLine(to: CGPoint(x: r, y: top + ear))
    p.addQuadCurve(to: CGPoint(x: r + ear, y: top), control: CGPoint(x: r, y: top))
    p.closeSubpath()
    return p
}

/// Creature body: 660 wide, top corners radius 240, runs off the bottom of the icon.
func bodyPath() -> CGPath {
    let rect = CGRect(x: 182, y: 330, width: 660, height: 760), r: CGFloat = 240, p = CGMutablePath()
    p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
    p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
    p.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.minY), tangent2End: CGPoint(x: rect.minX + r, y: rect.minY), radius: r)
    p.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
    p.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.minY), tangent2End: CGPoint(x: rect.maxX, y: rect.minY + r), radius: r)
    p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
    p.closeSubpath()
    return p
}

/// `frost` is how white the ice is: the crystals in the air and the rime on the creature's ears.
struct Theme { let top, middle, bottom: UInt32; let bloom: CGColor; let rim: CGColor; let blush: CGColor; let frost: CGFloat }
let light = Theme(top: 0xE9F6FE, middle: 0xC6E8FB, bottom: 0x7CCBF5, bloom: color(0xFFFFFF, alpha: 0.95), rim: color(0xFFFFFF, alpha: 0.34), blush: color(0xFF8FA3, alpha: 0.8), frost: 1)
let dark = Theme(top: 0x1B2A38, middle: 0x101A24, bottom: 0x070B10, bloom: color(0xBFE6FB, alpha: 0.2), rim: color(0xDDF1FC, alpha: 0.42), blush: color(0xFF8FA3, alpha: 0.55), frost: 0.8)

/// Frosted glass: mostly white, turning freeze blue only in the lower half, with a soft glare top left.
func fillBackground(_ c: CGContext, _ t: Theme) {
    if let g = gradient([color(t.top), color(t.middle), color(t.bottom)], [0, 0.45, 1]) {
        c.drawLinearGradient(g, start: CGPoint(x: 0, y: 100), end: CGPoint(x: 0, y: 924), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
    if let g = gradient([t.bloom, t.bloom.copy(alpha: 0)!]) {
        c.drawRadialGradient(g, startCenter: CGPoint(x: 250, y: 180), startRadius: 0, endCenter: CGPoint(x: 250, y: 180), endRadius: 520, options: [])
    }
}

/// A four-pointed ice crystal: two thin diamonds crossed.
func crystalPath(centerX x: CGFloat, centerY y: CGFloat, radius r: CGFloat) -> CGPath {
    let waist = r * 0.16, p = CGMutablePath()
    p.move(to: CGPoint(x: x, y: y - r))
    p.addQuadCurve(to: CGPoint(x: x + r, y: y), control: CGPoint(x: x + waist, y: y - waist))
    p.addQuadCurve(to: CGPoint(x: x, y: y + r), control: CGPoint(x: x + waist, y: y + waist))
    p.addQuadCurve(to: CGPoint(x: x - r, y: y), control: CGPoint(x: x - waist, y: y + waist))
    p.addQuadCurve(to: CGPoint(x: x, y: y - r), control: CGPoint(x: x - waist, y: y - waist))
    p.closeSubpath()
    return p
}

/// Crystals and flecks of snow in the air around the creature, never on it. Each has a faint blue edge so
/// the white ones still read where the glass itself is white.
func drawFrost(_ c: CGContext, _ t: Theme) {
    let crystals: [(x: CGFloat, y: CGFloat, radius: CGFloat, alpha: CGFloat)] = [
        (800, 236, 58, 1), (888, 404, 26, 0.9), (206, 286, 34, 0.9), (118, 520, 20, 0.8)
    ]
    for crystal in crystals {
        let path = crystalPath(centerX: crystal.x, centerY: crystal.y, radius: crystal.radius)
        c.saveGState()
        c.setShadow(offset: .zero, blur: crystal.radius * 0.5, color: color(0x5FB4E6, alpha: 0.55 * crystal.alpha))
        c.addPath(path); c.setFillColor(color(0xFFFFFF, alpha: crystal.alpha * t.frost)); c.fillPath()
        c.restoreGState()
    }
    let flecks: [(x: CGFloat, y: CGFloat, radius: CGFloat)] = [(690, 178, 9), (318, 196, 8), (908, 560, 8), (140, 398, 7), (566, 232, 6)]
    for fleck in flecks {
        c.saveGState()
        c.setShadow(offset: .zero, blur: fleck.radius, color: color(0x5FB4E6, alpha: 0.5))
        c.setFillColor(color(0xFFFFFF, alpha: 0.9 * t.frost))
        c.fillEllipse(in: CGRect(x: fleck.x - fleck.radius, y: fleck.y - fleck.radius, width: fleck.radius * 2, height: fleck.radius * 2))
        c.restoreGState()
    }
}

/// Rime settled on the top of the head: white along the upper edge, gone a little way down.
func drawRime(_ c: CGContext, _ t: Theme) {
    c.saveGState()
    c.addPath(bodyPath()); c.clip()
    if let g = gradient([color(0xFFFFFF, alpha: 0.62 * t.frost), color(0xFFFFFF, alpha: 0.16 * t.frost), color(0xFFFFFF, alpha: 0)], [0, 0.4, 1]) {
        c.drawLinearGradient(g, start: CGPoint(x: 0, y: 330), end: CGPoint(x: 0, y: 470), options: [])
    }
    c.restoreGState()
}

func drawIcon(_ c: CGContext, pixels: CGFloat, theme t: Theme) {
    let s = pixels / canvas
    let squircle = squirclePath()

    // Drop shadow under the icon body. Shadow offset/blur are in device space (y-up).
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -12 * s), blur: 26 * s, color: color(0x0B2233, alpha: 0.32))
    c.addPath(squircle); c.setFillColor(color(0x000000)); c.fillPath()
    c.restoreGState()

    c.saveGState()
    c.addPath(squircle); c.clip()
    fillBackground(c, t)
    drawFrost(c, t)

    // Creature body with its own soft shadow, in the blue-black of the Frost palette's ink.
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -14 * s), blur: 40 * s, color: color(0x0B2233, alpha: 0.3))
    c.addPath(bodyPath()); c.setFillColor(color(0x070B10)); c.fillPath()
    c.restoreGState()
    drawRime(c, t)

    // Inner rim on the body.
    c.saveGState()
    c.addPath(bodyPath()); c.clip()
    c.addPath(bodyPath()); c.setStrokeColor(t.rim); c.setLineWidth(8); c.strokePath()
    c.restoreGState()

    // Cut the notch out of the head: repaint the background inside the notch shape. The leftovers are the ears.
    c.saveGState()
    c.addPath(notchPath(centerX: 512, top: 329, width: 250, height: 150, ear: 36, bottom: 62)); c.clip()
    fillBackground(c, t)
    c.restoreGState()

    // Eyes (looking up-right) and blush.
    let gaze = CGPoint(x: 0.45, y: -0.1)
    for side in [CGFloat(-1), 1] {
        let x = 512 + side * 122, y: CGFloat = 610
        c.setFillColor(color(0xFFFFFF)); c.fillEllipse(in: CGRect(x: x - 54, y: y - 66, width: 108, height: 132))
        let px = x + gaze.x * 20, py = y + gaze.y * 26
        c.setFillColor(color(0x070B10)); c.fillEllipse(in: CGRect(x: px - 28, y: py - 30, width: 56, height: 60))
        c.setFillColor(color(0xFFFFFF)); c.fillEllipse(in: CGRect(x: px + 1, y: py - 20, width: 18, height: 18))
        c.setFillColor(t.blush); c.fillEllipse(in: CGRect(x: 512 + side * 208 - 38, y: 692, width: 76, height: 40))
    }

    // Specular rim: bright at the top, faint at the bottom.
    c.addPath(squircle); c.setLineWidth(10); c.replacePathWithStrokedPath(); c.clip()
    if let g = gradient([color(0xFFFFFF, alpha: 0.95), color(0xFFFFFF, alpha: 0.2), color(0xFFFFFF, alpha: 0.1), color(0xFFFFFF, alpha: 0.5)], [0, 0.25, 0.8, 1]) {
        c.drawLinearGradient(g, start: CGPoint(x: 0, y: 100), end: CGPoint(x: 0, y: 924), options: [])
    }
    c.restoreGState()
}

func renderIcon(pixels: Int, theme: Theme) -> CGImage? {
    guard let c = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                            space: sRGB, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    c.interpolationQuality = .high
    // Flip to y-down and scale the 1024 design canvas to the output size.
    c.translateBy(x: 0, y: CGFloat(pixels)); c.scaleBy(x: 1, y: -1)
    c.scaleBy(x: CGFloat(pixels) / canvas, y: CGFloat(pixels) / canvas)
    drawIcon(c, pixels: CGFloat(pixels), theme: theme)
    return c.makeImage()
}

func writePNG(_ image: CGImage, to url: URL) throws {
    guard let d = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { throw CocoaError(.fileWriteUnknown) }
    CGImageDestinationAddImage(d, image, nil)
    guard CGImageDestinationFinalize(d) else { throw CocoaError(.fileWriteUnknown) }
}

let args = CommandLine.arguments.dropFirst()
let outputDirectory = URL(fileURLWithPath: args.first(where: { !$0.hasPrefix("--") }) ?? ".")
let theme = args.contains("--dark") ? dark : light
var entries: [[String: String]] = []
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let fileName = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        guard let image = renderIcon(pixels: points * scale, theme: theme) else { fatalError("Could not render \(fileName)") }
        try writePNG(image, to: outputDirectory.appendingPathComponent(fileName))
        entries.append(["idiom": "mac", "scale": "\(scale)x", "size": "\(points)x\(points)", "filename": fileName])
    }
}
let contents: [String: Any] = ["images": entries, "info": ["author": "xcode", "version": 1]]
let json = try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
try json.write(to: outputDirectory.appendingPathComponent("Contents.json"))
print("Wrote \(entries.count) icons to \(outputDirectory.path)")
