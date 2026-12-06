import SwiftUI

/// The Tray and the Drop Area share one tab: both are about content dropped on the notch.
struct ShelfSettingsView: View {
    @Bindable var shelf: ShelfSettings

    var body: some View {
        Form {
            traySection
            openingSection
            dropAreaSection
        }
        .formStyle(.grouped)
    }

    private var traySection: some View {
        Section {
            Stepper(value: $shelf.trayWidth, in: ShelfSettings.widthRange) {
                LabeledContent("Tray width", value: "\(shelf.trayWidth) cells")
            }
        } header: {
            Text("Tray")
        } footer: {
            Text(
                "Files you drag from Finder or the desktop are kept as references and never copied or deleted. "
                    + "Images, links and text dropped from apps are saved in CoolNotch's own folder and deleted when "
                    + "you remove them from the tray. Drag an item out to copy it; hold Option while you start "
                    + "dragging to move it."
            )
        }
    }

    private var openingSection: some View {
        Section {
            Toggle("Open the Tray when it has files", isOn: $shelf.opensTrayWhenFilled)
            Toggle("Remember the last tab", isOn: $shelf.remembersLastTab)
        } header: {
            Text("Opening the notch")
        } footer: {
            Text("With both on, the Tray wins while it holds anything.")
        }
    }

    private var dropAreaSection: some View {
        Section {
            Toggle("Drop straight into the Tray", isOn: $shelf.dropsStraightIntoTray)
            Stepper(value: $shelf.dropAreaWidth, in: ShelfSettings.widthRange) {
                LabeledContent("Drop area width", value: "\(shelf.dropAreaWidth) cells")
            }
        } header: {
            Text("Drop Area")
        } footer: {
            Text(
                "The drop area appears when you drag files, images, links or text onto the notch. It offers the "
                    + "Tray and AirDrop; with \"Drop straight into the Tray\" on, the Tray is the only target."
            )
        }
    }
}
