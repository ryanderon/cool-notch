import Foundation
import Observation

/// Settings of the two file surfaces: the Tray tab and the Drop Area.
@Observable
final class ShelfSettings {
    static let widthRange = 6...16

    private enum Keys {
        static let trayWidth = SettingKey(name: "tray.width", defaultValue: 11)
        static let dropAreaWidth = SettingKey(name: "dropArea.width", defaultValue: 11)
        static let dropsStraightIntoTray = SettingKey(name: "dropArea.dropsStraightIntoTray", defaultValue: false)
        static let opensTrayWhenFilled = SettingKey(name: "tray.opensWhenFilled", defaultValue: false)
        static let remembersLastTab = SettingKey(name: "tray.remembersLastTab", defaultValue: false)
    }

    @ObservationIgnored private let defaults: UserDefaults

    /// Widths are in nook cells.
    var trayWidth: Int {
        didSet { defaults.set(trayWidth, for: Keys.trayWidth) }
    }
    var dropAreaWidth: Int {
        didSet { defaults.set(dropAreaWidth, for: Keys.dropAreaWidth) }
    }
    /// A drag over the notch shows the tray as the only target instead of the Tray and AirDrop tiles.
    var dropsStraightIntoTray: Bool {
        didSet { defaults.set(dropsStraightIntoTray, for: Keys.dropsStraightIntoTray) }
    }
    /// Opening the notch lands on the Tray tab while it holds anything.
    var opensTrayWhenFilled: Bool {
        didSet { defaults.set(opensTrayWhenFilled, for: Keys.opensTrayWhenFilled) }
    }
    /// Opening the notch returns to the tab that was open last.
    var remembersLastTab: Bool {
        didSet { defaults.set(remembersLastTab, for: Keys.remembersLastTab) }
    }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        trayWidth = defaults.value(for: Keys.trayWidth)
        dropAreaWidth = defaults.value(for: Keys.dropAreaWidth)
        dropsStraightIntoTray = defaults.value(for: Keys.dropsStraightIntoTray)
        opensTrayWhenFilled = defaults.value(for: Keys.opensTrayWhenFilled)
        remembersLastTab = defaults.value(for: Keys.remembersLastTab)
    }

    func resetToDefaults() {
        trayWidth = Keys.trayWidth.defaultValue
        dropAreaWidth = Keys.dropAreaWidth.defaultValue
        dropsStraightIntoTray = Keys.dropsStraightIntoTray.defaultValue
        opensTrayWhenFilled = Keys.opensTrayWhenFilled.defaultValue
        remembersLastTab = Keys.remembersLastTab.defaultValue
    }
}
