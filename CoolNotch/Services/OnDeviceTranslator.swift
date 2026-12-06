import Foundation
import NaturalLanguage
import Translation

/// Apple's on-device translation, used to bridge languages the on-device language model doesn't speak
/// (Indonesian, for example): text is translated to English, processed, and the answer translated back.
/// Only runs on request, and never downloads anything by itself.
enum OnDeviceTranslator {
    static let english = Locale.Language(identifier: "en")

    /// The language the text is mostly written in, or nil when it's too short or mixed to tell.
    static func dominantLanguage(of text: String) -> Locale.Language? {
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(String(text.prefix(1_000)))
        guard let language = recognizer.dominantLanguage, language != .undetermined else { return nil }
        return Locale.Language(identifier: language.rawValue)
    }

    static func isInstalled(from source: Locale.Language, to target: Locale.Language) async -> Bool {
        await LanguageAvailability(preferredStrategy: .highFidelity).status(from: source, to: target) == .installed
    }

    static func translate(_ text: String, from source: Locale.Language, to target: Locale.Language) async throws -> String {
        guard !isSameLanguage(source, target) else { return text }
        guard await isInstalled(from: source, to: target) else {
            // Name the language the user has to download, not English.
            let missing = isSameLanguage(source, english) ? target : source
            throw AssistantError.translationNotInstalled(displayName(of: missing))
        }
        let session = TranslationSession(installedSource: source, target: target, preferredStrategy: .highFidelity)
        return try await session.translate(text).targetText
    }

    static func isSameLanguage(_ first: Locale.Language, _ second: Locale.Language) -> Bool {
        first.languageCode == second.languageCode
    }

    static func displayName(of language: Locale.Language) -> String {
        language.languageCode.flatMap { Locale(identifier: "en").localizedString(forLanguageCode: $0.identifier) }
            ?? language.minimalIdentifier
    }
}
