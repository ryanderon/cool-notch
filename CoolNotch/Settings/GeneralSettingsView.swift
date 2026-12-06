import SwiftUI

struct GeneralSettingsView: View {
    let settings: SettingsStore

    var body: some View {
        Form {
            BehaviorSection(general: settings.general)
            MediaPlayersSection(general: settings.general)
            AppearanceSection(general: settings.general)
            ClosingSection(general: settings.general)
            NotchSizeSection(general: settings.general)
            HandlerSection(general: settings.general)
            Section {
                Toggle("Demo mode", isOn: Bindable(settings.general).demoMode)
                Button("Reset Settings", action: settings.resetToDefaults)
                Button("Quit CoolNotch") { NSApplication.shared.terminate(nil) }
            }
        }
        .formStyle(.grouped)
    }
}

private struct BehaviorSection: View {
    @Bindable var general: GeneralSettings

    var body: some View {
        Section {
            LaunchAtLoginToggle()
            Picker("Show in fullscreen", selection: $general.showInFullscreen) {
                ForEach(FullscreenVisibility.allCases) { Text($0.title).tag($0) }
            }
            Toggle("Always open on hover", isOn: $general.alwaysOpenOnHover)
            Toggle("Disable haptics", isOn: $general.disableHaptics)
        }
    }
}

private struct AppearanceSection: View {
    @Bindable var general: GeneralSettings

    var body: some View {
        Section("Appearance") {
            Toggle("Prefer round buttons", isOn: $general.preferRoundButtons)
            Picker("Nook background", selection: $general.nookBackground) {
                ForEach(NookBackgroundStyle.allCases) { Text($0.title).tag($0) }
            }
            Stepper(value: $general.contentPadding, in: GeneralSettings.contentPaddingRange) {
                LabeledContent("Content padding", value: "\(general.contentPadding) px")
            }
        }
    }
}

private struct ClosingSection: View {
    @Bindable var general: GeneralSettings

    var body: some View {
        Section {
            Picker("Close the nook", selection: $general.nookCloseBehavior) {
                ForEach(NookCloseBehavior.allCases) { Text($0.title).tag($0) }
            }
            Toggle("Lock open after typing", isOn: $general.lockWhileTyping)
        } header: {
            Text("Closing")
        } footer: {
            Text("The nook stays open while you type, play with your pet, or chat with it. Switching to another app "
                + "closes it, unless closing is manual. To close it any time, use the ⌃ button in its header or swipe up "
                + "with two fingers on the trackpad while the pointer is over the notch.")
        }
    }
}

private struct NotchSizeSection: View {
    @Bindable var general: GeneralSettings

    var body: some View {
        Section {
            Stepper(value: $general.notchFineTuneWidth, in: GeneralSettings.notchFineTuneWidthRange) {
                LabeledContent("Width offset", value: "\(general.notchFineTuneWidth) px")
            }
            Stepper(value: $general.notchFineTuneHeight, in: GeneralSettings.notchFineTuneHeightRange) {
                LabeledContent("Height offset", value: "\(general.notchFineTuneHeight) px")
            }
        } header: {
            Text("Notch size")
        } footer: {
            Text("Adjust if the closed notch doesn't blend with the physical one.")
        }
    }
}

private struct HandlerSection: View {
    @Bindable var general: GeneralSettings

    var body: some View {
        Section {
            Toggle("Show handler on screens without a notch", isOn: $general.handlerEnabled)
            Group {
                Stepper(value: $general.handlerWidth, in: GeneralSettings.handlerWidthRange, step: 4) {
                    LabeledContent("Handler width", value: "\(general.handlerWidth) px")
                }
                Stepper(value: $general.handlerHeight, in: GeneralSettings.handlerHeightRange) {
                    LabeledContent("Handler height", value: "\(general.handlerHeight) px")
                }
                Toggle("Transparent until hovered", isOn: $general.handlerTransparent)
            }
            .disabled(!general.handlerEnabled)
        } header: {
            Text("Screens without a notch")
        }
    }
}

private struct MediaPlayersSection: View {
    @Bindable var general: GeneralSettings

    var body: some View {
        Section {
            ForEach(MediaPlayerGroup.allCases) { group in
                Toggle(group.title, isOn: binding(for: group))
            }
        } header: {
            Text("Media players")
        } footer: {
            Text("Spotify and Apple Music report changes on their own. Browsers are checked every few seconds "
                + "while one is open, and each needs \"Allow JavaScript from Apple Events\" (Safari: Develop menu; "
                + "Chrome, Edge, Brave, Arc: View > Developer).")
        }
    }

    private func binding(for group: MediaPlayerGroup) -> Binding<Bool> {
        Binding(
            get: { general.mediaPlayers.contains(group) },
            set: { isOn in
                if isOn {
                    general.mediaPlayers.insert(group)
                } else {
                    general.mediaPlayers.remove(group)
                }
            }
        )
    }
}
