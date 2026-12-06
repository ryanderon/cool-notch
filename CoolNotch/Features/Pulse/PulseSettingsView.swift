import SwiftUI

struct PulseSettingsView: View {
    @Bindable var pulse: PulseSettings

    var body: some View {
        Form {
            Section {
                Stepper(value: $pulse.sampleInterval, in: PulseSettings.sampleIntervalRange) {
                    LabeledContent("Update every", value: intervalText)
                }
            } header: {
                Text("Sampling")
            } footer: {
                Text("Pulse only measures while its widget is on screen in the open nook. "
                    + "Add the widget in the Nook settings.")
            }
            Section("Readings beside CPU") {
                Toggle("Memory", isOn: $pulse.showsMemory)
                Toggle("Network", isOn: $pulse.showsNetwork)
                Toggle("Battery", isOn: $pulse.showsBattery)
            }
            Section {
                Toggle("Glow when the Mac runs hot", isOn: $pulse.glowsWhenHot)
            } header: {
                Text("Heat")
            } footer: {
                Text("The notch glows when macOS reports a serious or critical thermal state. This works with the "
                    + "widget off, and needs \"Glow when something needs attention\" turned on in Theme.")
            }
        }
        .formStyle(.grouped)
    }

    private var intervalText: String {
        pulse.sampleInterval == 1 ? "1 second" : "\(pulse.sampleInterval) seconds"
    }
}
