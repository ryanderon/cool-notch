import Foundation

/// The two halves of the Claude tab. Only one is on screen at a time.
enum ClaudePane: CaseIterable, Identifiable {
    /// What the Claude Code sessions are doing.
    case progress
    case chat

    var id: Self { self }

    var title: String {
        switch self {
        case .progress: "Progress"
        case .chat: "Chat"
        }
    }

    var systemImage: String {
        switch self {
        case .progress: "checklist"
        case .chat: "text.bubble"
        }
    }

    /// The pane the tab opens on. Progress is the tab's main view; the chat comes first only when there is
    /// a conversation to return to and no session to watch.
    static func initial(hasSessions: Bool, hasConversation: Bool) -> ClaudePane {
        hasConversation && !hasSessions ? .chat : .progress
    }
}
