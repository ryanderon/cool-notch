import Foundation

/// The models offered for the nook chat. IDs are the current Claude API model IDs, complete as written.
nonisolated enum ClaudeChatModel: String, CaseIterable, Identifiable, Sendable {
    case opus = "claude-opus-5-5"
    case sonnet = "claude-sonnet-5-5"
    case haiku = "claude-haiku-5-5"
    case fable = "claude-fable-5-2"

    var id: Self { self }

    var title: String {
        switch self {
        case .opus: "Claude Opus 5.5"
        case .sonnet: "Claude Sonnet 5.5"
        case .haiku: "Claude Haiku 5.5"
        case .fable: "Claude Fable 5.2"
        }
    }

    /// Shown under the picker. No prices: they change more often than the app ships.
    var summary: String {
        switch self {
        case .opus: "The default: the strongest of the three everyday models."
        case .sonnet: "Faster and cheaper than Opus."
        case .haiku: "The fastest and the cheapest."
        case .fable: "The most capable, and the slowest and most expensive."
        }
    }

    /// Claude Haiku 5.5 has no server-side fallback for declined requests and rejects the parameter's list form.
    var supportsServerFallback: Bool {
        self != .haiku
    }
}
