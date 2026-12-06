import SwiftUI
import UniformTypeIdentifiers

struct AppRuleSettingsView: View {
    @Bindable var appRules: AppRuleSettings

    var body: some View {
        Form {
            Section {
                if appRules.rules.isEmpty {
                    Text("No rules yet.")
                        .foregroundStyle(.secondary)
                }
                ForEach($appRules.rules) { $rule in
                    AppRuleRow(rule: $rule) { appRules.remove(rule.id) }
                }
                Button("Add App…", action: chooseApp)
            } header: {
                Text("While an app is in front")
            } footer: {
                Text("For example, hide the notch during presentations or games. CoolNotch only listens for app "
                    + "switches while at least one rule exists.")
            }
        }
        .formStyle(.grouped)
    }

    private func chooseApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(filePath: "/Applications")
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url,
              let bundleID = Bundle(url: url)?.bundleIdentifier else { return }
        let name = FileManager.default.displayName(atPath: url.path(percentEncoded: false))
        appRules.add(AppRule(bundleID: bundleID, appName: name.replacing(".app", with: ""), action: .hideNotch))
    }
}

private struct AppRuleRow: View {
    @Binding var rule: AppRule
    let remove: () -> Void

    var body: some View {
        HStack {
            AppIcon(bundleID: rule.bundleID)
            Picker(rule.appName, selection: $rule.action) {
                ForEach(AppRuleAction.allCases) { Text($0.title).tag($0) }
            }
            Button(action: remove) { Image(systemName: "minus.circle.fill") }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Remove rule")
        }
    }
}

private struct AppIcon: View {
    let bundleID: String

    var body: some View {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path(percentEncoded: false)))
                .resizable()
                .frame(width: 20, height: 20)
        } else {
            Image(systemName: "app.dashed").frame(width: 20, height: 20)
        }
    }
}
