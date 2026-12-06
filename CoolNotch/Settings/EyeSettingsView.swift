import SwiftUI

struct EyeSettingsView: View {
    @Environment(AppModel.self) private var model
    @Bindable var eye: EyeSettings
    @State private var isKeyboardTrusted = KeyboardActivityMonitor.isTrusted

    var body: some View {
        Form {
            Section {
                Toggle("Enable Eye", isOn: $eye.isEnabled)
            } footer: {
                Text("A pair of eyes that follow your cursor. Mouse tracking runs only while the eyes are visible.")
            }
            lookSection
            Section {
                Toggle("Show when the notch is closed", isOn: $eye.showWhenClosed)
                Toggle("Show when the notch is open", isOn: $eye.showWhenOpen)
                Toggle("Blink", isOn: $eye.blinks)
                Toggle("Fall asleep when the cursor is idle", isOn: $eye.sleepsWhenIdle)
            }
            .disabled(!eye.isEnabled)
            Section {
                Toggle("React to Claude Code and alerts", isOn: $eye.reactsToActivity)
            } header: {
                Text("Around the app")
            } footer: {
                Text("The eyes look worried when Claude Code asks for permission or the notch glows for something "
                    + "urgent, and smile when Claude finishes. While the teleprompter is open they are put away, so "
                    + "nothing moves next to the camera.")
            }
            .disabled(!eye.isEnabled)
            typingSection
        }
        .formStyle(.grouped)
        .onAppear { isKeyboardTrusted = KeyboardActivityMonitor.isTrusted }
    }

    private var lookSection: some View {
        Section {
            EyeStylePreview(style: eye.style, colors: model.eyeColors)
            Picker("Style", selection: $eye.style) {
                ForEach(EyeStyle.allCases) { Text($0.title).tag($0) }
            }
            if eye.style.usesTint {
                Picker("Color", selection: $eye.tint) {
                    ForEach(EyeTint.allCases) { Text($0.title).tag($0) }
                }
            }
        } header: {
            Text("Look")
        } footer: {
            Text("The eyes take their colors from the palette chosen under Theme. Click the preview to poke it.")
        }
        .disabled(!eye.isEnabled)
    }

    private var typingSection: some View {
        Section {
            Toggle("React to typing", isOn: $eye.reactsToTyping)
            if eye.reactsToTyping && !isKeyboardTrusted {
                LabeledContent("Accessibility permission") {
                    HStack {
                        Button("Allow…") { KeyboardActivityMonitor.requestTrust() }
                        Button("Check again") { isKeyboardTrusted = KeyboardActivityMonitor.isTrusted }
                    }
                }
            }
        } header: {
            Text("Typing")
        } footer: {
            Text("The eyes focus while you type fast, get dizzy after a long sprint, raise a brow at lots of "
                + "backspacing, nod on Return, and politely close while you type a password. macOS asks for "
                + "Accessibility permission to see key presses; CoolNotch never reads what you type.")
        }
        .disabled(!eye.isEnabled)
    }
}

/// The selected style at twice its notch size, on the notch's black. The two eyes are plain layers that are
/// not registered with the tracker, so the preview runs nothing until it is clicked.
private struct EyeStylePreview: View {
    private static let diameter: CGFloat = 24

    let style: EyeStyle
    let colors: EyeColors

    var body: some View {
        HStack(spacing: Self.diameter * 0.3) {
            EyePreview(side: .left, style: style, colors: colors)
            EyePreview(side: .right, style: style, colors: colors)
        }
        .frame(width: Self.diameter * 2.3, height: Self.diameter)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(Color(cgColor: EyeColor.notchBlack), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview of the \(style.title) style")
    }
}
