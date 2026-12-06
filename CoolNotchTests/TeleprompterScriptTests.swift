import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct TeleprompterScriptTests {
    private let fileURL = FileManager.default.temporaryDirectory
        .appending(path: "CoolNotchTests-teleprompter-\(UUID().uuidString).json")

    private func makeStore() -> TeleprompterStore {
        TeleprompterStore(document: LocalDocument(store: JSONFileStore(fileURL: fileURL)))
    }

    @Test func wordsAreCountedAcrossSpacesAndLineBreaks() {
        #expect(TeleprompterScript(text: "Hello there.\n\nGeneral  Kenobi").wordCount == 4)
        #expect(TeleprompterScript().wordCount == 0)
    }

    @Test func whitespaceOnlyCountsAsNoScript() {
        #expect(TeleprompterScript().isBlank)
        #expect(TeleprompterScript(text: " \n\t\n").isBlank)
        #expect(!TeleprompterScript(text: "a").isBlank)
    }

    @Test func pastedTextLosesWindowsLineEndingsAndOuterBlankLines() {
        let script = TeleprompterScript(pasted: "\r\n  First line\r\nSecond line\r\n\r\n")

        #expect(script.text == "First line\nSecond line")
    }

    @Test func pastingIntoAnEmptyPanelReplacesAtOnce() {
        let outcome = TeleprompterPasteOutcome(clipboard: "Good morning.\n", current: TeleprompterScript())

        #expect(outcome == .replace(TeleprompterScript(text: "Good morning.")))
    }

    @Test func pastingOverAScriptAsksFirst() {
        let current = TeleprompterScript(text: "Old words")
        let outcome = TeleprompterPasteOutcome(clipboard: "New words", current: current)

        #expect(outcome == .confirmReplacing(TeleprompterScript(text: "New words")))
    }

    @Test func aClipboardWithoutTextIsReported() {
        let current = TeleprompterScript(text: "Old words")

        #expect(TeleprompterPasteOutcome(clipboard: nil, current: current) == .clipboardHasNoText)
        #expect(TeleprompterPasteOutcome(clipboard: " \n", current: current) == .clipboardHasNoText)
    }

    @Test func aNewScriptStartsTheSessionOver() {
        let store = makeStore()
        store.replaceScript(TeleprompterScript(text: "First draft"))
        store.phase = .paused
        store.readingProgress = 0.6

        store.replaceScript(TeleprompterScript(text: "Second draft"))

        #expect(store.phase == .ready)
        #expect(store.readingProgress == 0)
    }

    @Test func savingTheSameScriptKeepsTheReadingPosition() {
        let store = makeStore()
        store.replaceScript(TeleprompterScript(text: "Same words"))
        store.phase = .paused
        store.readingProgress = 0.6

        store.replaceScript(TeleprompterScript(text: "Same words"))

        #expect(store.phase == .paused)
        #expect(store.readingProgress == 0.6)
    }

    @Test func scriptSurvivesARelaunch() throws {
        let store = makeStore()
        store.replaceScript(TeleprompterScript(text: "Remember me"))
        store.flushPendingSave()

        #expect(makeStore().script == TeleprompterScript(text: "Remember me"))
        try FileManager.default.removeItem(at: fileURL)
    }

    @Test func settingsDefaults() throws {
        let settings = TeleprompterSettings(defaults: try makeIsolatedDefaults())

        #expect(settings.wordsPerMinute == 140)
        #expect(settings.fontSize == 17)
        #expect(!settings.isMirrored)
        #expect(settings.startsWithCountdown)
        #expect(settings.pausesOnHover)
        #expect(settings.countdownLength == 3)
    }

    @Test func settingsPersistAndClampStoredValues() throws {
        let defaults = try makeIsolatedDefaults()
        let settings = TeleprompterSettings(defaults: defaults)
        settings.startsWithCountdown = false
        settings.isMirrored = true
        defaults.set(900, forKey: "teleprompter.wordsPerMinute")
        defaults.set(4, forKey: "teleprompter.fontSize")

        let reloaded = TeleprompterSettings(defaults: defaults)

        #expect(reloaded.countdownLength == 0)
        #expect(reloaded.isMirrored)
        #expect(reloaded.wordsPerMinute == 300)
        #expect(reloaded.fontSize == 13)
    }
}
