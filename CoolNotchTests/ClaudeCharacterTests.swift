import CoreGraphics
import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct ClaudeCharacterTests {
    private let palette = LofiPalette.named(.frost)
    private let look = ClaudeCharacterLook(coat: .accent, crest: .antenna)

    private func frames(_ pose: ClaudeCharacterPose, look: ClaudeCharacterLook? = nil) -> [PetPixelGrid] {
        ClaudeCharacterArt.frames(for: look ?? self.look, pose: pose, palette: palette)
    }

    private func colors(in grid: PetPixelGrid) -> Set<PetRGB> {
        Set(grid.pixels.compactMap { $0 })
    }

    @Test func aSessionKeepsItsLooksAndSessionsDiffer() {
        let ids = (0..<40).map { "session-\($0)" }

        #expect(ClaudeCharacterLook(seed: "abc") == ClaudeCharacterLook(seed: "abc"))
        #expect(Set(ids.map(ClaudeCharacterLook.init(seed:))).count > 10)
    }

    @Test(arguments: [
        ("Bash", ClaudeToolKind.terminal), ("Edit", .writing), ("Write", .writing), ("Read", .reading),
        ("Grep", .reading), ("WebSearch", .web), ("Agent", .delegating), ("mcp__linear__search", .other)
    ])
    func toolsMapToWhatACharacterActsOut(tool: String, kind: ClaudeToolKind) {
        #expect(ClaudeToolKind(tool: tool) == kind)
        #expect(ClaudeToolKind(tool: nil) == .thinking)
    }

    @Test func thePoseFollowsThePhase() {
        #expect(ClaudeCharacterPose(status: .sample(.idle)) == .resting)
        #expect(ClaudeCharacterPose(status: .sample(.working, detail: "Bash")) == .working(.terminal))
        #expect(ClaudeCharacterPose(status: .sample(.working)) == .working(.thinking))
        #expect(ClaudeCharacterPose(status: .sample(.needsPermission, detail: "Bash")) == .asking)
        #expect(ClaudeCharacterPose(status: .sample(.waitingForInput)) == .waiting)
        #expect(ClaudeCharacterPose(status: .sample(.finished)) == .done)
        #expect(ClaudeCharacterPose(helper: ClaudeHelper(id: "h", type: nil, tool: "Read")) == .working(.reading))
    }

    @Test func onlyWorkLoopsAndARaisedHandStopsWavingOnItsOwn() {
        #expect(ClaudeCharacterPose.working(.terminal).playback?.repeatCount == .infinity)
        #expect(ClaudeCharacterPose.asking.playback?.repeatCount == 6)
        for still in [ClaudeCharacterPose.resting, .waiting, .done] {
            #expect(still.playback == nil)
            #expect(frames(still).count == 1)
        }
    }

    @Test func everyFrameIsASixteenPixelSquareWithACharacterInIt() {
        let poses: [ClaudeCharacterPose] = [.resting, .working(.terminal), .working(.thinking), .asking, .waiting, .done]

        for pose in poses {
            for frame in frames(pose) {
                #expect(frame.width == ClaudeCharacterArt.side)
                #expect(frame.height == ClaudeCharacterArt.side)
                #expect(frame.pixels.compactMap { $0 }.count > 60)
            }
        }
    }

    @Test func aWorkingCharacterBobsBetweenTwoBeats() {
        let working = frames(.working(.terminal))

        #expect(working.count == 8)
        #expect(working[0] != working[1])
        #expect(working[0] == working[2])
        // The blink.
        #expect(working[6] != working[0])
    }

    @Test func theHandWaves() {
        let asking = frames(.asking)

        #expect(asking.count == 2)
        #expect(asking[0] != asking[1])
    }

    @Test func signalIsOnlyEverTheMarkOfACharacterThatNeedsTheUser() {
        let signal = PetRGB(palette.signal)
        let calm: [ClaudeCharacterPose] = [.resting, .working(.terminal), .working(.web), .waiting, .done]

        for coat in ClaudeCharacterLook.Coat.allCases {
            let look = ClaudeCharacterLook(coat: coat, crest: .cap)
            #expect(frames(.asking, look: look).allSatisfy { colors(in: $0).contains(signal) })
            for pose in calm {
                #expect(frames(pose, look: look).allSatisfy { !colors(in: $0).contains(signal) })
            }
        }
    }

    @Test func everyToolAndEveryCrestDrawsDifferently() {
        let kinds: [ClaudeToolKind] = [.thinking, .terminal, .writing, .reading, .web, .delegating, .other]
        let tools = kinds.map { frames(.working($0))[0] }
        let crests = ClaudeCharacterLook.Crest.allCases.map {
            frames(.waiting, look: ClaudeCharacterLook(coat: .accent, crest: $0))[0]
        }

        #expect(Set(tools.map(\.pixels)).count == kinds.count)
        #expect(Set(crests.map(\.pixels)).count == ClaudeCharacterLook.Crest.allCases.count)
    }

    @Test(arguments: LofiPaletteName.allCases)
    func theCharacterIsRedrawnInEveryPalette(name: LofiPaletteName) {
        let other = LofiPalette.named(name)
        let coat = ClaudeCharacterPaints(coat: .accent, palette: other).coat

        let frame = ClaudeCharacterArt.frames(for: look, pose: .waiting, palette: other)[0]

        #expect(coat == PetRGB(other.accent))
        #expect(frame.pixels.contains(coat))
    }

    @Test func aFrameBecomesAnImage() {
        #expect(frames(.done)[0].makeImage()?.width == ClaudeCharacterArt.side)
    }
}
