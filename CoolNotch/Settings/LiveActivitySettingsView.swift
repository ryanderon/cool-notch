import SwiftUI

struct LiveActivitySettingsView: View {
    @Bindable var liveActivities: LiveActivitySettings

    var body: some View {
        Form {
            Section {
                LiveActivityPreview(liveActivities: liveActivities)
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
            }
            Section {
                Toggle("Enable live activities", isOn: $liveActivities.isEnabled)
                Stepper(value: $liveActivities.inactivityTimeout, in: LiveActivitySettings.inactivityTimeoutRange) {
                    LabeledContent("Hide after inactivity", value: "\(liveActivities.inactivityTimeout) s")
                }
                Toggle("Interactive (click performs the activity's action)", isOn: $liveActivities.isInteractive)
                Toggle("Quick Peek on hover", isOn: $liveActivities.quickPeek)
                Toggle("Unhide automatically after swiping away", isOn: $liveActivities.unhideAutomatically)
                Toggle("Show song changes", isOn: $liveActivities.showSongChange)
                Toggle("Hide on screens without a notch", isOn: $liveActivities.hideOnNonNotched)
            }
            SpacingSection(liveActivities: liveActivities)
            ActivityKindsSection(liveActivities: liveActivities)
                .disabled(!liveActivities.isEnabled)
            HardwareKeysSection(liveActivities: liveActivities)
                .disabled(!liveActivities.isEnabled)
            MediaEffectSection(liveActivities: liveActivities)
        }
        .formStyle(.grouped)
    }
}

private struct ActivityKindsSection: View {
    @Bindable var liveActivities: LiveActivitySettings

    var body: some View {
        Section("Activities") {
            Grid(alignment: .leading, verticalSpacing: 6) {
                GridRow {
                    Text("Activity").foregroundStyle(.secondary)
                    Text("Enabled").foregroundStyle(.secondary)
                    Text("In fullscreen").foregroundStyle(.secondary)
                }
                ForEach(LiveActivityKind.allCases) { kind in
                    GridRow {
                        Text(kind.title)
                        Toggle("", isOn: membership(of: kind, in: $liveActivities.enabledKinds)).labelsHidden()
                        Toggle("", isOn: membership(of: kind, in: $liveActivities.visibleInFullscreen)).labelsHidden()
                    }
                }
            }
        }
    }

    private func membership(of kind: LiveActivityKind, in set: Binding<Set<LiveActivityKind>>) -> Binding<Bool> {
        Binding(
            get: { set.wrappedValue.contains(kind) },
            set: { isMember in
                if isMember {
                    set.wrappedValue.insert(kind)
                } else {
                    set.wrappedValue.remove(kind)
                }
            }
        )
    }
}

private struct MediaEffectSection: View {
    @Bindable var liveActivities: LiveActivitySettings

    var body: some View {
        Section("Media") {
            Picker("Effect", selection: $liveActivities.mediaEffect) {
                ForEach(MediaEffect.allCases) { Text($0.title).tag($0) }
            }
            Toggle("Color effects from album artwork", isOn: $liveActivities.coloredEffects)
            Stepper(value: $liveActivities.albumCornerRadius, in: LiveActivitySettings.albumCornerRadiusRange) {
                LabeledContent("Artwork corner radius", value: "\(liveActivities.albumCornerRadius)")
            }
        }
    }
}

/// A mock of the media live activity, using the current effect settings. Its loop runs only while this
/// settings pane is on screen: leaving the pane removes the view and its layers.
private struct LiveActivityPreview: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let liveActivities: LiveActivitySettings

    var body: some View {
        HStack(spacing: 0) {
            MediaArtworkThumbnail(size: 22)
                .frame(width: 60)
            Color.clear.frame(width: 120)
            MediaVisualizer(
                effect: liveActivities.mediaEffect,
                colors: model.media.visualizerColors(for: liveActivities, palette: model.settings.theme.theme.palette),
                pose: reduceMotion ? .still : .looping
            )
            .frame(width: VisualizerLayers.designBox.width, height: VisualizerLayers.designBox.height)
            .frame(width: 60)
        }
        .frame(height: 32)
        .background(UnevenRoundedRectangle(bottomLeadingRadius: 12, bottomTrailingRadius: 12).fill(.black))
    }
}

/// The distances around the album and the equalizer, each on its own slider, so the wings can be fitted
/// to the real notch by eye.
private struct SpacingSection: View {
    @Bindable var liveActivities: LiveActivitySettings

    var body: some View {
        let sides = LiveActivitySettings.sidePaddingRange
        Section {
            ValueSlider(title: "Album, left", value: $liveActivities.albumLeft, range: sides, unit: "pt")
            ValueSlider(title: "Album, right", value: $liveActivities.albumRight, range: sides, unit: "pt")
            ValueSlider(title: "Equalizer, left", value: $liveActivities.equalizerLeft, range: sides, unit: "pt")
            ValueSlider(title: "Equalizer, right", value: $liveActivities.equalizerRight, range: sides, unit: "pt")
            ValueSlider(title: "Top and bottom", value: $liveActivities.paddingY, range: LiveActivitySettings.paddingYRange, unit: "pt")
        } header: {
            Text("Spacing beside the notch")
        } footer: {
            Text("Left is toward the left edge of the screen. Other live activities use the same spacing: their icon sits where the album is, their value where the equalizer is. More space on top and bottom makes the album and equalizer smaller.")
        }
    }
}

/// The switch that hands the volume, brightness, and keyboard backlight keys to CoolNotch, and the
/// permission macOS wants for it.
private struct HardwareKeysSection: View {
    @Environment(AppModel.self) private var model
    @Bindable var liveActivities: LiveActivitySettings
    @State private var isTrusted = AccessibilityTrust.isGranted

    var body: some View {
        Section {
            Toggle("Replace the macOS volume and brightness display", isOn: $liveActivities.replacesSystemHUD)
            if liveActivities.replacesSystemHUD && !isTrusted {
                LabeledContent("Accessibility permission") {
                    HStack {
                        Button("Allow…", action: AccessibilityTrust.request)
                        Button("Check Again", action: recheckTrust)
                    }
                }
            }
        } header: {
            Text("Volume and Brightness Keys")
        } footer: {
            Text("While off, the notch shows the volume next to the macOS display. While on, CoolNotch takes the "
                + "volume, brightness, and keyboard backlight keys, changes the level itself, and the notch is the "
                + "only display. macOS asks for Accessibility permission before an app may take a key. A key "
                + "CoolNotch cannot serve, and every key while the nook is open, still goes to macOS.")
        }
        .onAppear(perform: recheckTrust)
    }

    private func recheckTrust() {
        isTrusted = AccessibilityTrust.isGranted
        model.refreshSystemSources()
    }
}
