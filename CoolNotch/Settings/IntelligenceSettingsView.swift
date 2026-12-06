import OSLog
import SwiftUI
import Translation

/// Apple Intelligence status, and the translation packs that let it work with languages the on-device model
/// doesn't speak (such as Indonesian). Downloads go through the system's own permission prompt.
struct IntelligenceSettingsView: View {
    @State private var language = IntelligenceSettingsView.suggestedLanguage
    @State private var isInstalled = false
    @State private var downloadRequest: TranslationSession.Configuration?

    var body: some View {
        Form {
            Section {
                LabeledContent("Apple Intelligence", value: OnDeviceAssistant.unavailableReason ?? "Ready")
            } footer: {
                Text("Summaries, translations, to-dos, and pet chat run on this Mac. Nothing is sent anywhere.")
            }
            Section {
                Picker("Language", selection: $language) {
                    ForEach(Self.bridgedLanguages, id: \.self) { Text(OnDeviceTranslator.displayName(of: $0)).tag($0) }
                }
                LabeledContent("Translation") {
                    if isInstalled {
                        Label("Installed", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button("Download") {
                            downloadRequest = TranslationSession.Configuration(source: language, target: OnDeviceTranslator.english)
                        }
                    }
                }
            } header: {
                Text("Other languages")
            } footer: {
                Text("Apple Intelligence doesn't read every language yet. With the language downloaded, CoolNotch "
                    + "translates text to English, works on it, and translates the answer back.")
            }
        }
        .formStyle(.grouped)
        .task(id: language) { await refreshStatus() }
        .translationTask(downloadRequest) { session in
            do {
                try await session.prepareTranslation()
            } catch {
                Logger.app.info("Translation download failed: \(String(describing: error), privacy: .public)")
            }
            await refreshStatus()
        }
    }

    private func refreshStatus() async {
        isInstalled = await OnDeviceTranslator.isInstalled(from: language, to: OnDeviceTranslator.english)
    }

    /// Languages the translator supports but the model doesn't; the ones that need a bridge.
    private static let bridgedLanguages: [Locale.Language] = ["id", "ms", "th", "hi", "ar", "ru", "pl", "uk", "cs", "ro"]
        .map(Locale.Language.init(identifier:))
        .filter { !OnDeviceAssistant.speaks($0) }

    /// The first of the user's languages that needs a bridge, else Indonesian.
    private static var suggestedLanguage: Locale.Language {
        let preferred = Locale.preferredLanguages.map(Locale.Language.init(identifier:))
        return bridgedLanguages.first { bridged in preferred.contains { OnDeviceTranslator.isSameLanguage($0, bridged) } }
            ?? Locale.Language(identifier: "id")
    }
}
