import Foundation
import Observation

/// What happens to the notch while a particular app is in front.
enum AppRuleAction: String, Codable, CaseIterable, Identifiable {
    case hideNotch
    case hideCompanions
    case hideLiveActivities

    var id: Self { self }

    var title: String {
        switch self {
        case .hideNotch: "Hide the notch"
        case .hideCompanions: "Hide Eye and Pet"
        case .hideLiveActivities: "Hide live activities"
        }
    }
}

struct AppRule: Codable, Identifiable, Equatable {
    let bundleID: String
    let appName: String
    var action: AppRuleAction

    var id: String { bundleID }
}

/// The combined effect of the rules for the app in front. Pure, so the rules are tested without AppKit.
struct AppRuleEffect: Equatable {
    var hidesNotch = false
    var hidesCompanions = false
    var hidesLiveActivities = false

    static let none = AppRuleEffect()

    init(hidesNotch: Bool = false, hidesCompanions: Bool = false, hidesLiveActivities: Bool = false) {
        self.hidesNotch = hidesNotch
        self.hidesCompanions = hidesCompanions
        self.hidesLiveActivities = hidesLiveActivities
    }

    init(frontmostBundleID: String?, rules: [AppRule]) {
        self.init()
        guard let frontmostBundleID else { return }
        for rule in rules where rule.bundleID == frontmostBundleID {
            switch rule.action {
            case .hideNotch: hidesNotch = true
            case .hideCompanions: hidesCompanions = true
            case .hideLiveActivities: hidesLiveActivities = true
            }
        }
    }
}

@Observable
final class AppRuleSettings {
    private enum Keys {
        static let rules = SettingKey<[AppRule]>(name: "appRules.rules", defaultValue: [])
    }

    @ObservationIgnored private let defaults: UserDefaults

    var rules: [AppRule] {
        didSet { defaults.setEncoded(rules, for: Keys.rules) }
    }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        rules = defaults.decodedValue(for: Keys.rules)
    }

    /// One rule per app; choosing an app again replaces its rule.
    func add(_ rule: AppRule) {
        rules.removeAll { $0.bundleID == rule.bundleID }
        rules.append(rule)
    }

    func remove(_ id: AppRule.ID) {
        rules.removeAll { $0.id == id }
    }

    func resetToDefaults() {
        rules = Keys.rules.defaultValue
    }
}
