import SwiftUI

struct TeleprompterSettingsView: View {
    @Environment(AppModel.self) private var model
    @Bindable var teleprompter: TeleprompterSettings

    private var script: TeleprompterScript { model.teleprompter.script }

    var body: some View {
        Form {
            scriptSection
            readingSection
            aidsSection
            Section {
                Button("Show Teleprompter", action: model.coordinator.showTeleprompter)
            }
        }
        .formStyle(.grouped)
    }

    private var scriptSection: some View {
        Section {
            TextEditor(text: scriptText)
                .font(.body)
                .frame(minHeight: 170)
                .accessibilityLabel("Script")
        } header: {
            Text("Script")
        } footer: {
            Text(scriptSummary)
        }
    }

    private var readingSection: some View {
        Section {
            Stepper(value: $teleprompter.wordsPerMinute, in: TeleprompterPace.range, step: TeleprompterPace.step) {
                LabeledContent("Reading speed", value: "\(teleprompter.wordsPerMinute) words per minute")
            }
            Stepper(value: $teleprompter.fontSize, in: TeleprompterSettings.fontSizeRange) {
                LabeledContent("Text size", value: "\(teleprompter.fontSize) pt")
            }
        } header: {
            Text("Reading")
        } footer: {
            Text("Relaxed speech is about 130 to 160 words per minute. The plus and minus buttons beside the "
                + "notch change the speed while you read.")
        }
    }

    private var aidsSection: some View {
        Section {
            Toggle("Count down 3, 2, 1 before starting", isOn: $teleprompter.startsWithCountdown)
            Toggle("Pause while the pointer is over the text", isOn: $teleprompter.pausesOnHover)
            Toggle("Mirror the text", isOn: $teleprompter.isMirrored)
        } footer: {
            Text("Mirroring flips the text left to right, for reading it off the glass of a beam-splitter rig.")
        }
    }

    private var scriptText: Binding<String> {
        Binding(
            get: { model.teleprompter.script.text },
            set: { model.teleprompter.replaceScript(TeleprompterScript(text: $0)) }
        )
    }

    private var scriptSummary: String {
        guard !script.isBlank else {
            return "Type or paste the text you want to read. It is saved on this Mac only."
        }
        let readingTime = TeleprompterPace.readingTime(
            wordCount: script.wordCount, wordsPerMinute: teleprompter.wordsPerMinute
        )
        let formattedTime = Duration.seconds(readingTime.rounded())
            .formatted(.units(allowed: [.minutes, .seconds], width: .abbreviated))
        return "\(script.wordCount) words, about \(formattedTime) at this reading speed."
    }
}
