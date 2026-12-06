import SwiftUI

/// Every pane of the Settings window, in sidebar order. Fourteen panes do not fit a toolbar,
/// so they are grouped in a sidebar by what they change.
enum SettingsPane: String, CaseIterable, Identifiable {
    case general, theme, gestures
    case liveActivities, nook, shelf
    case teleprompter, claude, pulse, intelligence
    case eye, pet
    case appRules, about

    var id: Self { self }

    var title: String {
        switch self {
        case .general: "General"
        case .theme: "Theme"
        case .gestures: "Gestures"
        case .liveActivities: "Live Activities"
        case .nook: "Nook"
        case .shelf: "Tray & Drop Area"
        case .teleprompter: "Teleprompter"
        case .claude: "Claude"
        case .pulse: "Pulse"
        case .intelligence: "Intelligence"
        case .eye: "Eye"
        case .pet: "Pet"
        case .appRules: "App Rules"
        case .about: "About"
        }
    }

    var systemImage: String {
        switch self {
        case .general: "gearshape"
        case .theme: "paintpalette"
        case .gestures: "hand.draw"
        case .liveActivities: "capsule.tophalf.filled"
        case .nook: "square.grid.2x2"
        case .shelf: "tray"
        case .teleprompter: "text.alignleft"
        case .claude: "text.bubble"
        case .pulse: "waveform.path.ecg"
        case .intelligence: "brain"
        case .eye: "eye"
        case .pet: "pawprint"
        case .appRules: "app.badge.checkmark"
        case .about: "info.circle"
        }
    }

    static let groups: [(title: String, panes: [SettingsPane])] = [
        ("Notch", [.general, .theme, .gestures]),
        ("Content", [.liveActivities, .nook, .shelf]),
        ("Tools", [.teleprompter, .claude, .pulse, .intelligence]),
        ("Companions", [.eye, .pet]),
        ("App", [.appRules, .about])
    ]
}

struct SettingsView: View {
    let model: AppModel

    /// The list wants an optional selection; clearing it keeps the current pane.
    private var selection: Binding<SettingsPane?> {
        Binding(get: { model.settingsPane }, set: { model.settingsPane = $0 ?? model.settingsPane })
    }

    var body: some View {
        NavigationSplitView {
            List(selection: selection) {
                ForEach(SettingsPane.groups, id: \.title) { group in
                    Section(group.title) {
                        ForEach(group.panes) { pane in
                            Label(pane.title, systemImage: pane.systemImage).tag(pane)
                        }
                    }
                }
            }
            .navigationSplitViewColumnWidth(190)
        } detail: {
            SettingsPaneView(pane: model.settingsPane, model: model)
                .navigationTitle(model.settingsPane.title)
        }
        .frame(width: 820, height: 580)
        .environment(model)
    }
}

private struct SettingsPaneView: View {
    let pane: SettingsPane
    let model: AppModel

    private var settings: SettingsStore { model.settings }

    var body: some View {
        switch pane {
        case .general: GeneralSettingsView(settings: settings)
        case .theme: ThemeSettingsView(theme: settings.theme, general: settings.general, glass: settings.glass)
        case .gestures: GestureSettingsView(gestures: settings.gestures)
        case .liveActivities: LiveActivitySettingsView(liveActivities: settings.liveActivities)
        case .nook: NookSettingsView(nook: settings.nook)
        case .shelf: ShelfSettingsView(shelf: settings.shelf)
        case .teleprompter: TeleprompterSettingsView(teleprompter: settings.teleprompter)
        case .claude: ClaudeSettingsView(claude: settings.claude)
        case .pulse: PulseSettingsView(pulse: settings.pulse)
        case .intelligence: IntelligenceSettingsView()
        case .eye: EyeSettingsView(eye: settings.eye)
        case .pet: PetSettingsView(pet: settings.pet)
        case .appRules: AppRuleSettingsView(appRules: settings.appRules)
        case .about: AboutSettingsView(updater: model.updater)
        }
    }
}
