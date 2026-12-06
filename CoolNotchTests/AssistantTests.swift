import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct AssistantTests {
    @Test func replyLinesDropBulletsAndNumbering() {
        let reply = "1. Email Budi\n- Book the room\n• 10am standup notes\n\nNONE"
        #expect(AssistantReplyParser.lines(from: reply) == ["Email Budi", "Book the room", "10am standup notes"])
    }

    @Test func noTasksReplyIsEmpty() {
        #expect(AssistantReplyParser.lines(from: "NONE").isEmpty)
    }

    @Test func systemLanguageIsOfferedOnlyWhenNotEnglish() {
        let english = Locale.Language(identifier: "en-US")
        let indonesian = Locale.Language(identifier: "id")
        #expect(TrayAssistantAction.available(systemLanguage: english).count == 3)
        #expect(TrayAssistantAction.available(systemLanguage: indonesian).contains(.translate(into: indonesian)))
    }

    @Test func errorsBecomeReadableMessages() {
        #expect(AssistantErrorMessage.text(for: AssistantError.unavailable("Turn it on")) == "Turn it on")
        #expect(AssistantErrorMessage.text(for: DocumentTextError.noText) == "This file has no readable text.")
    }

    @Test func readsTextFilesAndCutsLongOnes() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "assistant-\(UUID()).txt")
        try String(repeating: "a", count: 50).write(to: url, atomically: true, encoding: .utf8)
        #expect(DocumentTextReader.canRead(url))
        #expect(try await DocumentTextReader.text(of: url, limit: 10) == String(repeating: "a", count: 10))
        try FileManager.default.removeItem(at: url)
    }

    @Test func imagesAreNotReadable() {
        #expect(!DocumentTextReader.canRead(URL(filePath: "/tmp/photo.png")))
    }
}

@MainActor
struct PetPersonaTests {
    private let start = Date(timeIntervalSince1970: 1_790_769_600)

    @Test func personaKnowsSpeciesMoodAndStats() {
        let state = PetState.newborn(at: start)
        let instructions = PetPersona.instructions(
            species: .bunny, level: 3, mood: .happy, stats: PetStats(state: state, at: start)
        )
        #expect(instructions.contains("tiny bunny"))
        #expect(instructions.contains("level 3"))
        #expect(instructions.contains("Food 80%"))
        #expect(instructions.contains("don't need anything"))
    }

    @Test func lowestNeedIsHinted() {
        let state = PetState.newborn(at: start)
        let hungry = PetStats(state: state, at: start.addingTimeInterval(8 * 3600))
        let instructions = PetPersona.instructions(species: .cat, level: 1, mood: .hungry, stats: hungry)
        #expect(instructions.contains("very hungry"))
        #expect(instructions.contains("some food"))
    }
}
