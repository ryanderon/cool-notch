import CoreGraphics
import Foundation
import Testing
@testable import CoolNotch

/// The pet takes its props and marks from the lofi palette; its fur stays its own.
@MainActor
struct PetThemeTests {
    private let rainy = LofiPalette.named(.rainyWindow)
    private let dusk = LofiPalette.named(.duskCafe)

    private func painter(for species: PetType) -> PetOverlayPainter {
        PetOverlayPainter(species: species, transform: PetSpriteRenderer.poseTransform(PetPose()),
                          palette: PetPalette(species, lofi: rainy))
    }

    @Test(arguments: LofiPaletteName.allCases)
    func theBlobIsMadeOfTheAccentAndTheMouseIsOutlinedInIt(_ name: LofiPaletteName) {
        let lofi = LofiPalette.named(name)
        #expect(PetPalette(.blob, lofi: lofi).bodyRGB == PetRGB(lofi.accent))
        #expect(PetPalette(.mouse, lofi: lofi).lineRGB == PetRGB(lofi.accent))
    }

    @Test func furKeepsItsColorsWhileHeldThingsFollowThePalette() throws {
        #expect(PetPalette(.cat, lofi: rainy).bodyRGB == PetPalette(.cat, lofi: dusk).bodyRGB)
        #expect(PetPalette(.cat, lofi: rainy).themeAccentRGB != PetPalette(.cat, lofi: dusk).themeAccentRGB)
        let idle = PetAnimation.idle.pose(at: 0, species: .cat)
        let rainyIdle = try #require(PetSpriteRenderer.render(.cat, pose: idle, lofi: rainy))
        let duskIdle = try #require(PetSpriteRenderer.render(.cat, pose: idle, lofi: dusk))
        #expect(rainyIdle.dataProvider?.data == duskIdle.dataProvider?.data)
        let hungry = PetAnimation.hungry.pose(at: 0, species: .cat)
        let rainyBowl = try #require(PetSpriteRenderer.render(.cat, pose: hungry, lofi: rainy))
        let duskBowl = try #require(PetSpriteRenderer.render(.cat, pose: hungry, lofi: dusk))
        #expect(rainyBowl.dataProvider?.data != duskBowl.dataProvider?.data)
    }

    @Test(arguments: PetType.allCases)
    func headphonesMirrorAroundTheHeadAndCarryTheirOwnEdge(_ species: PetType) {
        let palette = PetPalette(species, lofi: rainy)
        let pixels = painter(for: species).pixels(for: .headphones)
        let cups = pixels.filter { $0.color == palette.themeAccentRGB }
        #expect(cups.count == 2 && cups.allSatisfy { $0.width == 2 && $0.height == 4 })
        let center = Int(PetSpriteRenderer.canvasSize / 2)
        #expect(cups.map(\.x).min().map { center - $0 } == cups.map { $0.x + $0.width }.max().map { $0 - center })
        #expect(pixels.contains { $0.color == palette.themeTextRGB })
        #expect(pixels.first?.color == PetPalette.inkRGB)
    }

    @Test func floatingMarksStayInTheCornerNoSpeciesReaches() {
        let palette = PetPalette(.cat, lofi: rainy)
        let cat = painter(for: .cat)
        #expect(cat.pixels(for: .thoughtTrail(count: 0)).isEmpty)
        let marks = cat.pixels(for: .thoughtTrail(count: 3)) + cat.pixels(for: .worryMark)
            + cat.pixels(for: .musicNote(rise: 0)) + cat.pixels(for: .musicNote(rise: 1))
        #expect(marks.allSatisfy { $0.x >= 0 && $0.y >= 0 && $0.x + $0.width <= 7 && $0.y + $0.height <= 13 })
        #expect(cat.pixels(for: .thoughtTrail(count: 3)).allSatisfy { $0.color == palette.themeAccentRGB })
        #expect(cat.pixels(for: .worryMark).allSatisfy { $0.color == palette.themeSignalRGB })
    }

    @Test func rainFallsOutsideTheUmbrella() {
        let palette = PetPalette(.cat, lofi: rainy)
        let center = PetSpriteRenderer.canvasSize / 2
        for phase in stride(from: CGFloat(0), to: 1, by: 0.1) {
            let drops = painter(for: .cat).pixels(for: .rain(phase: phase))
            #expect(drops.count == 3 && drops.allSatisfy { $0.color == palette.themeWaterRGB })
            #expect(drops.allSatisfy { abs(CGFloat($0.x) + 0.5 - center) > PetUmbrella.halfWidth })
            #expect(drops.allSatisfy { CGFloat($0.y) >= PetUmbrella.rimY && CGFloat($0.y) <= PetSpriteRenderer.groundY })
        }
    }
}

@MainActor
struct PetNeedTests {
    private let start = Date(timeIntervalSince1970: 1_750_000_000)

    @Test func aNeedIsCriticalOnlyBelowTheHungryThreshold() {
        let state = PetState.newborn(at: start)
        let fresh = PetStats(state: state, at: start)
        #expect(PetNeed.allCases.allSatisfy { !$0.isCritical(in: fresh) })
        // Eight hours on: food 80 - 64 = 16, fun 80 - 40 = 40, energy 80 - 48 = 32.
        let later = PetStats(state: state, at: start.addingTimeInterval(8 * 3600))
        #expect(PetNeed.food.isCritical(in: later))
        #expect(!PetNeed.fun.isCritical(in: later) && !PetNeed.energy.isCritical(in: later))
        #expect(PetNeed.food.level(in: later) == 16)
    }

    @Test func newBehaviorsAreOnByDefaultAndCanBeTurnedOff() throws {
        let defaults = try makeIsolatedDefaults()
        let settings = PetSettings(defaults: defaults)
        #expect(settings.watchesClaude && settings.listensToMusic && settings.usesUmbrellaInRain)
        settings.watchesClaude = false
        settings.usesUmbrellaInRain = false
        let reloaded = PetSettings(defaults: defaults)
        #expect(!reloaded.watchesClaude && reloaded.listensToMusic && !reloaded.usesUmbrellaInRain)
        #expect(EyeSettings(defaults: defaults).reactsToActivity)
    }

    @Test func thePetMentionsClaudeOnlyWhileItIsWatching() {
        #expect(PetPersona.note(about: .none) == nil)
        #expect(PetPersona.note(about: .watchingClaude)?.contains("working") == true)
        #expect(PetPersona.note(about: .worriedForClaude)?.contains("permission") == true)
    }
}
