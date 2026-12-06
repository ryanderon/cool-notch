import Foundation
import FoundationModels

enum AssistantError: Error, Equatable {
    case unavailable(String)
    case textTooLong
    /// The model doesn't speak this language and its translation pack isn't downloaded yet.
    case translationNotInstalled(String)
    case unsupportedLanguage
    case failed(String)
}

/// The only place CoolNotch talks to Apple's on-device language model. Nothing runs in the background: each
/// call is one request made because the user asked, and the model itself lives in a system process.
enum OnDeviceAssistant {
    /// The model's context window is small; longer documents are cut to their beginning.
    static let maximumInputCharacters = 6_000

    /// A readable reason when Apple Intelligence can't be used, or nil when it is ready.
    static var unavailableReason: String? {
        switch SystemLanguageModel.default.availability {
        case .available: nil
        case .unavailable(.appleIntelligenceNotEnabled): "Turn on Apple Intelligence in System Settings to use this."
        case .unavailable(.deviceNotEligible): "This Mac doesn't support Apple Intelligence."
        case .unavailable(.modelNotReady): "Apple Intelligence is still getting ready. Try again in a few minutes."
        case .unavailable: "Apple Intelligence isn't available right now."
        }
    }

    /// Whether the model itself reads and writes this language; others go through the translator.
    static func speaks(_ language: Locale.Language) -> Bool {
        SystemLanguageModel.default.supportedLanguages.contains { $0.languageCode == language.languageCode }
    }

    static func summarize(_ text: String) async throws -> String {
        try await bridged(text) { input in
            try await respond(
                instructions: "Summarize documents in at most three short bullet points starting with \"• \". "
                    + "Answer in the same language as the document.",
                prompt: input
            )
        }
    }

    /// The translator is made for this; the model is only a fallback when its language pack is missing.
    static func translate(_ text: String, into target: Locale.Language) async throws -> String {
        let input = String(text.prefix(maximumInputCharacters))
        guard let source = OnDeviceTranslator.dominantLanguage(of: input) else { throw AssistantError.unsupportedLanguage }
        do {
            return try await OnDeviceTranslator.translate(input, from: source, to: target)
        } catch AssistantError.translationNotInstalled(let name) {
            guard speaks(source), speaks(target) else { throw AssistantError.translationNotInstalled(name) }
            return try await respond(
                instructions: "Translate the user's text into \(OnDeviceTranslator.displayName(of: target)). "
                    + "Reply with the translation only.",
                prompt: input
            )
        }
    }

    /// One action item per line, without numbering or bullets.
    static func actionItems(in text: String) async throws -> [String] {
        let reply = try await bridged(text) { input in
            try await respond(
                instructions: "List the concrete tasks someone has to do based on the text, one short task per line, "
                    + "with no numbering, bullets, or extra words. Reply with NONE if there are no tasks.",
                prompt: input
            )
        }
        return AssistantReplyParser.lines(from: reply)
    }

    /// Runs `work` in a language the model understands: text in any other language is translated to English
    /// first, and the answer is translated back so the user reads it in their own language.
    /// Without the translation pack the model is still tried directly: it often copes with short text, and
    /// only when it refuses the language is the user asked to download the pack.
    static func bridged(_ text: String, work: (String) async throws -> String) async throws -> String {
        let input = String(text.prefix(maximumInputCharacters))
        guard let language = OnDeviceTranslator.dominantLanguage(of: input), !speaks(language) else {
            return try await work(input)
        }
        guard await OnDeviceTranslator.isInstalled(from: language, to: OnDeviceTranslator.english) else {
            do {
                return try await work(input)
            } catch AssistantError.unsupportedLanguage {
                throw AssistantError.translationNotInstalled(OnDeviceTranslator.displayName(of: language))
            }
        }
        let english = try await OnDeviceTranslator.translate(input, from: language, to: OnDeviceTranslator.english)
        let reply = try await work(english)
        guard reply.uppercased() != "NONE" else { return reply }
        return try await OnDeviceTranslator.translate(reply, from: OnDeviceTranslator.english, to: language)
    }

    /// A fresh session per conversation keeps each chat's short history separate.
    static func makeChat(instructions: String) throws -> AssistantChat {
        if let unavailableReason {
            throw AssistantError.unavailable(unavailableReason)
        }
        return AssistantChat(session: LanguageModelSession(instructions: instructions))
    }

    private static func respond(instructions: String, prompt: String) async throws -> String {
        if let unavailableReason {
            throw AssistantError.unavailable(unavailableReason)
        }
        let session = LanguageModelSession(instructions: instructions)
        return try await AssistantChat(session: session).reply(to: prompt)
    }
}

/// A conversation that remembers its own turns. Released when its view goes away.
final class AssistantChat {
    private let session: LanguageModelSession

    fileprivate init(session: LanguageModelSession) {
        self.session = session
    }

    /// Messages in languages the model doesn't speak are translated in and out, like documents.
    func send(_ message: String) async throws -> String {
        try await OnDeviceAssistant.bridged(message) { try await reply(to: $0) }
    }

    fileprivate func reply(to message: String) async throws -> String {
        do {
            return try await session.respond(to: message).content
        } catch let error as LanguageModelSession.GenerationError {
            switch error {
            case .exceededContextWindowSize: throw AssistantError.textTooLong
            case .unsupportedLanguageOrLocale: throw AssistantError.unsupportedLanguage
            default: throw AssistantError.failed(error.localizedDescription)
            }
        }
    }
}

/// Cleans up model replies. Pure, so it is tested without the model.
enum AssistantReplyParser {
    /// Leading bullets ("- ", "• ", "* ") or numbering ("1. ", "2) "); words like "10am" are left alone.
    private static let listMarker = /^\s*(?:[-•*]|\d+[.)])\s+/

    static func lines(from reply: String) -> [String] {
        reply.split(whereSeparator: \.isNewline)
            .map { $0.replacing(listMarker, with: "").trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && $0.uppercased() != "NONE" }
    }
}
