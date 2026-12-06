import SwiftUI

struct ThemeSettingsView: View {
    @Bindable var theme: ThemeSettings
    @Bindable var general: GeneralSettings
    @Bindable var glass: LiquidGlassSettings

    var body: some View {
        Form {
            Section("Palette") {
                PalettePicker(selection: $theme.palette)
            }
            Section("Panel") {
                Picker("Background", selection: $general.nookBackground) {
                    ForEach(NookBackgroundStyle.allCases) { Text($0.title).tag($0) }
                }
                if general.nookBackground == .translucent {
                    ValueSlider(title: "Darkness", value: $glass.darkness, range: LiquidGlassSettings.darknessRange, unit: "%")
                    ValueSlider(title: "Rim light", value: $glass.rimLight, range: LiquidGlassSettings.percentRange, unit: "%")
                }
            }
            if general.nookBackground == .liquidGlass {
                LiquidGlassSection(glass: glass)
            }
            Section("Texture") {
                Toggle("Film grain", isOn: $theme.showsGrain)
                Toggle("Rain behind the open nook", isOn: $theme.showsRain)
                Toggle("Glow when something needs attention", isOn: $theme.isGlowEnabled)
            }
        }
        .formStyle(.grouped)
    }
}

/// Every dial of the glass panel. The open notch follows them live, so open it and tune by eye.
private struct LiquidGlassSection: View {
    @Bindable var glass: LiquidGlassSettings

    var body: some View {
        Section {
            Picker("Glass", selection: $glass.isClear) {
                Text("Clear").tag(true)
                Text("Frosted").tag(false)
            }
            .pickerStyle(.segmented)
            Picker("Tint", selection: $glass.tint) {
                ForEach(GlassTint.allCases) { Text($0.title).tag($0) }
            }
            ValueSlider(title: "Darkness", value: $glass.darkness, range: LiquidGlassSettings.darknessRange, unit: "%")
            ValueSlider(title: "Opacity", value: $glass.opacity, range: LiquidGlassSettings.percentRange, unit: "%")
            ValueSlider(title: "Black top", value: $glass.topFade, range: LiquidGlassSettings.topFadeRange, unit: "pt")
            ValueSlider(title: "Rim light", value: $glass.rimLight, range: LiquidGlassSettings.percentRange, unit: "%")
            ValueSlider(
                title: "Liquid merge", value: $glass.mergeDistance, range: LiquidGlassSettings.mergeDistanceRange, unit: "pt"
            )
            Toggle("Tab bar reacts to presses", isOn: $glass.isTabBarInteractive)
            Button("Reset Liquid Glass values", action: glass.resetToDefaults)
        } header: {
            Text("Liquid Glass")
        } footer: {
            Text("Clear glass bends what is behind the panel; Frosted blurs it. Darkness is how strongly the glass is tinted. Opacity hides what is behind the panel, from see-through to solid, while the edge keeps bending it. Black top is how far the black bar fades down into the glass. Liquid merge is how close the tab bar must be to the panel before the two flow together: they sit 10 pt apart, so above 10 they stay joined.")
        }
    }
}

/// Each palette is shown as the panel would look in it: its floor, a card, a line of text, and the accent.
private struct PalettePicker: View {
    @Binding var selection: LofiPaletteName

    var body: some View {
        HStack(spacing: 10) {
            ForEach(LofiPaletteName.allCases) { name in
                Button { selection = name } label: {
                    PaletteSwatch(name: name, isSelected: selection == name)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(name.title)
                .accessibilityAddTraits(selection == name ? .isSelected : [])
            }
        }
    }
}

private struct PaletteSwatch: View {
    let name: LofiPaletteName
    let isSelected: Bool

    private var palette: LofiPalette { .named(name) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(palette.surface.color)
                .frame(height: 34)
                .overlay(alignment: .bottomLeading) {
                    Capsule().fill(palette.accent.color).frame(width: 26, height: 5).padding(7)
                }
            Text(name.title.lowercased())
                .font(LofiFont.label(11))
                .foregroundStyle(palette.text.color)
        }
        .padding(8)
        .frame(maxWidth: .infinity)
        .background(palette.ink.color, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 2)
        )
    }
}
