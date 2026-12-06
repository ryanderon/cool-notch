import Foundation
import Observation

enum PetType: String, Codable, CaseIterable, Identifiable {
    case cat
    case dog
    case blob
    case bunny
    case duck
    case mouse

    var id: Self { self }

    var title: String {
        switch self {
        case .cat: "Cat"
        case .dog: "Dog"
        case .blob: "Blob"
        case .bunny: "Bunny"
        case .duck: "Duck"
        case .mouse: "Mouse"
        }
    }
}

@Observable
final class PetSettings {
    /// The card's width in nook cells; wider leaves more room for chats and games.
    static let cardWidthRange = 4...8

    private enum Keys {
        static let isEnabled = SettingKey(name: "pet.enabled", defaultValue: false)
        static let type = SettingKey<PetType?>(name: "pet.type", defaultValue: nil)
        static let hungerNotifications = SettingKey(name: "pet.hungerNotifications", defaultValue: true)
        static let cardWidth = SettingKey(name: "pet.cardWidth", defaultValue: 5)
        static let watchesClaude = SettingKey(name: "pet.watchesClaude", defaultValue: true)
        static let listensToMusic = SettingKey(name: "pet.listensToMusic", defaultValue: true)
        static let usesUmbrellaInRain = SettingKey(name: "pet.usesUmbrellaInRain", defaultValue: true)
    }

    @ObservationIgnored private let defaults: UserDefaults

    var isEnabled: Bool {
        didSet { defaults.set(isEnabled, for: Keys.isEnabled) }
    }

    /// Nil until the user picks a pet on first enable.
    var type: PetType? {
        didSet { defaults.setEncoded(type, for: Keys.type) }
    }
    var hungerNotifications: Bool {
        didSet { defaults.set(hungerNotifications, for: Keys.hungerNotifications) }
    }
    var cardWidth: Int {
        didSet { defaults.set(cardWidth, for: Keys.cardWidth) }
    }
    /// Watch Claude Code work, worry while it waits for permission, and hop when it finishes.
    var watchesClaude: Bool {
        didSet { defaults.set(watchesClaude, for: Keys.watchesClaude) }
    }
    /// Put on headphones and nod along while music plays.
    var listensToMusic: Bool {
        didSet { defaults.set(listensToMusic, for: Keys.listensToMusic) }
    }
    /// Open an umbrella on the pet's card while rain runs down the open nook.
    var usesUmbrellaInRain: Bool {
        didSet { defaults.set(usesUmbrellaInRain, for: Keys.usesUmbrellaInRain) }
    }

    /// The pet only exists once it is enabled and a type has been chosen.
    var activeType: PetType? { isEnabled ? type : nil }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        isEnabled = defaults.value(for: Keys.isEnabled)
        type = defaults.decodedValue(for: Keys.type)
        hungerNotifications = defaults.value(for: Keys.hungerNotifications)
        cardWidth = min(max(defaults.value(for: Keys.cardWidth), Self.cardWidthRange.lowerBound), Self.cardWidthRange.upperBound)
        watchesClaude = defaults.value(for: Keys.watchesClaude)
        listensToMusic = defaults.value(for: Keys.listensToMusic)
        usesUmbrellaInRain = defaults.value(for: Keys.usesUmbrellaInRain)
    }

    /// The chosen pet type is kept: resetting settings must not orphan the pet's saved stats.
    func resetToDefaults() {
        isEnabled = Keys.isEnabled.defaultValue
        hungerNotifications = Keys.hungerNotifications.defaultValue
        cardWidth = Keys.cardWidth.defaultValue
        watchesClaude = Keys.watchesClaude.defaultValue
        listensToMusic = Keys.listensToMusic.defaultValue
        usesUmbrellaInRain = Keys.usesUmbrellaInRain.defaultValue
    }
}
