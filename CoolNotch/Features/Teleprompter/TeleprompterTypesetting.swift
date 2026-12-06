import AppKit
import CoreText

/// A script broken into lines for one column, laid out once. Lines sit on a fixed pitch rather than their
/// natural leading, so the focus band can be exactly one line tall and every line passes through it alike.
struct TeleprompterTypesetting {
    /// Generous spacing: the eye has to find the next line while the text is moving. Whole points keep
    /// every line on the same pixel row of its strip.
    static func linePitch(forFontSize fontSize: CGFloat) -> CGFloat {
        (fontSize * 1.5).rounded()
    }

    let lines: [CTLine]
    let columnWidth: CGFloat
    let linePitch: CGFloat
    /// From the top of a line's box down to its baseline.
    let baselineOffset: CGFloat

    init(text: String, fontSize: CGFloat, columnWidth: CGFloat) {
        let font = Self.readingFont(size: fontSize)
        let linePitch = Self.linePitch(forFontSize: fontSize)
        self.columnWidth = columnWidth
        self.linePitch = linePitch
        baselineOffset = (linePitch - (font.ascender - font.descender)) / 2 + font.ascender
        lines = Self.breakLines(NSAttributedString(string: text, attributes: [.font: font]), width: columnWidth)
    }

    var height: CGFloat { CGFloat(lines.count) * linePitch }

    /// The scroll ends with the last line in the focus band, so the text travels one line less than its height.
    var scrollDistance: CGFloat { CGFloat(max(lines.count - 1, 0)) * linePitch }

    /// The AppKit twin of `LofiFont.label`: Core Text cannot draw with a SwiftUI `Font`.
    private static func readingFont(size: CGFloat) -> NSFont {
        let system = NSFont.systemFont(ofSize: size, weight: .medium)
        guard let rounded = system.fontDescriptor.withDesign(.rounded) else { return system }
        return NSFont(descriptor: rounded, size: size) ?? system
    }

    private static func breakLines(_ text: NSAttributedString, width: CGFloat) -> [CTLine] {
        let typesetter = CTTypesetterCreateWithAttributedString(text)
        var lines: [CTLine] = []
        var start = 0
        while start < text.length {
            // A column narrower than one glyph suggests a zero-length break; taking one character anyway
            // keeps this loop finite.
            let count = max(CTTypesetterSuggestLineBreak(typesetter, start, Double(width)), 1)
            lines.append(CTTypesetterCreateLine(typesetter, CFRange(location: start, length: count)))
            start += count
        }
        return lines
    }
}

/// A run of consecutive lines drawn into one bitmap.
struct TeleprompterStrip {
    let image: CGImage
    let lineRange: Range<Int>
}

extension TeleprompterTypesetting {
    /// Strips stay far below the GPU's texture limit however long the script is.
    private static let maximumStripHeight: CGFloat = 512

    /// The lines as alpha-only bitmaps. The text is used as a mask, so it needs coverage but no color:
    /// one byte per pixel instead of four keeps a ten-minute script at a few megabytes.
    func makeStrips(scale: CGFloat) -> [TeleprompterStrip] {
        let linesPerStrip = max(Int(Self.maximumStripHeight / linePitch), 1)
        return stride(from: 0, to: lines.count, by: linesPerStrip).compactMap { first in
            let range = first..<min(first + linesPerStrip, lines.count)
            return stripImage(for: range, scale: scale).map { TeleprompterStrip(image: $0, lineRange: range) }
        }
    }

    /// One layer per strip, stacked from the top of the text down (`y` grows upward in layer coordinates).
    func makeStripLayers(scale: CGFloat) -> [CALayer] {
        makeStrips(scale: scale).map { strip in
            let layer = CALayer()
            layer.contents = strip.image
            layer.contentsScale = scale
            layer.frame = CGRect(
                x: 0,
                y: height - CGFloat(strip.lineRange.upperBound) * linePitch,
                width: columnWidth,
                height: CGFloat(strip.lineRange.count) * linePitch
            )
            return layer
        }
    }

    private func stripImage(for range: Range<Int>, scale: CGFloat) -> CGImage? {
        let height = CGFloat(range.count) * linePitch
        // Core Graphics ignores the color space of an alpha-only context but the initializer requires one.
        guard let context = CGContext(
            data: nil,
            width: Int((columnWidth * scale).rounded(.up)),
            height: Int((height * scale).rounded(.up)),
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceGray(),
            bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue
        ) else { return nil }
        context.scaleBy(x: scale, y: scale)
        for (row, line) in lines[range].enumerated() {
            let baseline = height - CGFloat(row) * linePitch - baselineOffset
            context.textPosition = CGPoint(x: centeredIndent(for: line), y: baseline)
            CTLineDraw(line, context)
        }
        return context.makeImage()
    }

    /// Centered lines keep the reader's gaze under the camera instead of pulling it to the left edge.
    /// The space that ends a wrapped line is not part of what gets centered.
    private func centeredIndent(for line: CTLine) -> CGFloat {
        let inkWidth = CTLineGetTypographicBounds(line, nil, nil, nil) - CTLineGetTrailingWhitespaceWidth(line)
        return max((columnWidth - inkWidth) / 2, 0)
    }
}
