import CoreGraphics
import CoreText
import Testing
@testable import CoolNotch

@MainActor
struct TeleprompterTypesettingTests {
    private func typeset(_ text: String, columnWidth: CGFloat = 400) -> TeleprompterTypesetting {
        TeleprompterTypesetting(text: text, fontSize: 16, columnWidth: columnWidth)
    }

    @Test func linesSitOnAWholePointPitch() {
        #expect(TeleprompterTypesetting.linePitch(forFontSize: 16) == 24)
        #expect(TeleprompterTypesetting.linePitch(forFontSize: 17) == 26)
    }

    @Test func anEmptyScriptHasNoLines() {
        let typesetting = typeset("")

        #expect(typesetting.lines.isEmpty)
        #expect(typesetting.height == 0)
        #expect(typesetting.scrollDistance == 0)
    }

    @Test func aSingleLineHasNowhereToScroll() {
        let typesetting = typeset("Hello")

        #expect(typesetting.lines.count == 1)
        #expect(typesetting.height == 24)
        #expect(typesetting.scrollDistance == 0)
    }

    @Test func everyLineBreakStartsANewLine() {
        let typesetting = typeset("One\nTwo\n\nFour")

        #expect(typesetting.lines.count == 4)
        #expect(typesetting.scrollDistance == 72)
    }

    @Test func longParagraphsWrapInsideTheColumn() {
        let paragraph = Array(repeating: "teleprompter", count: 60).joined(separator: " ")
        let typesetting = typeset(paragraph, columnWidth: 300)

        #expect(typesetting.lines.count > 5)
        for line in typesetting.lines {
            let inkWidth = CTLineGetTypographicBounds(line, nil, nil, nil) - CTLineGetTrailingWhitespaceWidth(line)
            #expect(inkWidth <= 300)
        }
    }

    @Test func aColumnNarrowerThanOneGlyphStillTerminates() {
        #expect(typeset("abc", columnWidth: 1).lines.count == 3)
    }

    @Test func stripsCoverEveryLineOnceAndStayShort() {
        let typesetting = typeset(Array(repeating: "line", count: 90).joined(separator: "\n"))
        let strips = typesetting.makeStrips(scale: 2)

        #expect(strips.flatMap { Array($0.lineRange) } == Array(0..<90))
        #expect(strips.count == 5)
        for strip in strips {
            #expect(strip.image.width == 800)
            #expect(strip.image.height == strip.lineRange.count * 48)
            #expect(strip.image.bitsPerPixel == 8)
        }
    }
}
