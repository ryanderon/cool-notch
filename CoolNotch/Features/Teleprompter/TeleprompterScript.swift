import Foundation

/// The text the teleprompter scrolls.
struct TeleprompterScript: Codable, Equatable {
    var text = ""

    /// Nothing a reader could read: empty, or only spaces and line breaks.
    var isBlank: Bool { text.allSatisfy(\.isWhitespace) }

    var wordCount: Int { text.split(whereSeparator: \.isWhitespace).count }
}

extension TeleprompterScript {
    /// Text copied out of a document or a chat usually carries Windows line endings and trailing blank
    /// lines; left in, they would scroll as empty space after the last sentence.
    init(pasted text: String) {
        self.init(
            text: text
                .replacingOccurrences(of: "\r\n", with: "\n")
                .replacingOccurrences(of: "\r", with: "\n")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }
}

/// What the "Paste Script" button does with the clipboard.
enum TeleprompterPasteOutcome: Equatable {
    case clipboardHasNoText
    case replace(TeleprompterScript)
    /// A script is already loaded and pasting has no undo, so the reader confirms first.
    case confirmReplacing(TeleprompterScript)

    init(clipboard: String?, current: TeleprompterScript) {
        let pasted = TeleprompterScript(pasted: clipboard ?? "")
        if pasted.isBlank {
            self = .clipboardHasNoText
        } else if current.isBlank || current == pasted {
            self = .replace(pasted)
        } else {
            self = .confirmReplacing(pasted)
        }
    }
}
