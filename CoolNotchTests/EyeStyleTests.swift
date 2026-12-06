import QuartzCore
import Testing
@testable import CoolNotch

@MainActor
struct EyeStyleTests {
    private let palette = LofiPalette.named(.rainyWindow)
    private var colors: EyeColors { EyeColors(palette: palette, tint: .accent) }

    private func renderers() -> [EyeRenderer] {
        [GooglyEyeRenderer(look: .googly(colors)), PillEyeRenderer(colors: colors), GooglyEyeRenderer(look: .cat(colors)),
         GooglyEyeRenderer(look: .hearts(colors)), GooglyEyeRenderer(look: .sleepy(colors)), PixelEyeRenderer(colors: colors)]
    }

    /// Keyframe animations line up only if every appearance yields the same properties in the same order.
    @Test func everyStyleDescribesEveryExpressionWithTheSameProperties() {
        let expressions: [EyeExpression] = [.happy, .surprised, .poke, .focused, .dizzy, .skeptical, .nod, .coverEyes, .worried]
        for renderer in renderers() {
            renderer.layout(in: CGRect(x: 0, y: 0, width: 12, height: 12), contentsScale: 2)
            let expected = renderer.properties(for: EyeAppearance(), side: .left).map(\.keyPath)
            for expression in expressions {
                let frames = EyeTimeline.frames(of: expression, side: .right, resting: EyeAppearance())
                for frame in frames {
                    #expect(renderer.properties(for: frame, side: .right).map(\.keyPath) == expected)
                }
            }
        }
    }

    /// The top lid's position is the fourth property; a lower lid center means a more closed eye.
    @Test func sleepyEyesNeverOpenFully() throws {
        func topLidY(_ renderer: GooglyEyeRenderer) throws -> CGFloat {
            renderer.layout(in: CGRect(x: 0, y: 0, width: 12, height: 12), contentsScale: 2)
            let property = renderer.properties(for: EyeAppearance(), side: .left)[3]
            return try #require(property.value as? NSValue).pointValue.y
        }
        #expect(try topLidY(GooglyEyeRenderer(look: .sleepy(colors))) < topLidY(GooglyEyeRenderer(look: .googly(colors))))
    }

    @Test func onlyPixelEyesStep() {
        #expect(renderers().map(\.prefersSteppedAnimation) == [false, false, false, false, false, true])
    }

    @Test(arguments: LofiPaletteName.allCases)
    func eyeColorsComeFromTheActivePalette(_ name: LofiPaletteName) {
        let palette = LofiPalette.named(name)
        let accented = EyeColors(palette: palette, tint: .accent)
        #expect(accented.sclera == palette.text && accented.pupil == palette.ink && accented.rim == palette.line)
        #expect(accented.tint == palette.accent)
        #expect(EyeColors(palette: palette, tint: .text).tint == palette.text)
    }

    /// A pupil has to stand out from the eyeball in every palette, or the eyes stop reading as eyes.
    @Test(arguments: LofiPaletteName.allCases)
    func pupilsContrastWithTheEyeball(_ name: LofiPaletteName) {
        let colors = EyeColors(palette: .named(name), tint: .accent)
        #expect(colors.pupil.contrastRatio(against: colors.sclera) > 7)
        #expect(colors.pupil.contrastRatio(against: colors.tint) > 4.5)
    }

    @Test func savedStyleAndColorNamesStillLoad() throws {
        let defaults = try makeIsolatedDefaults()
        defaults.set("glow", forKey: "eye.style")
        defaults.set("white", forKey: "eye.glowColor")
        let settings = EyeSettings(defaults: defaults)
        #expect(settings.style == .pill && settings.tint == .text)
        defaults.set("amber", forKey: "eye.glowColor")
        #expect(EyeSettings(defaults: defaults).tint == .accent)
    }

    @Test func onlyStylesWithAColoredPartOfferTheTint() {
        #expect(EyeStyle.allCases.filter(\.usesTint) == [.pill, .cat])
    }
}
