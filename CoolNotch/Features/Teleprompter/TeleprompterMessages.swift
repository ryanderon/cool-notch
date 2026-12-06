import SwiftUI

/// Shown instead of the text while there is no script: says why the panel is empty and offers both ways
/// to fill it.
struct TeleprompterEmptyState: View {
    @Environment(AppModel.self) private var model
    @Environment(\.lofi) private var theme
    let clipboardHadNoText: Bool
    let paste: () -> Void

    var body: some View {
        VStack(spacing: LofiMetric.gap) {
            Image(systemName: "text.alignleft")
                .font(.system(size: 20))
                .foregroundStyle(theme.muted)
            Text(message)
                .font(LofiFont.label(13, weight: .regular))
                .foregroundStyle(clipboardHadNoText ? theme.signal : theme.muted)
                .multilineTextAlignment(.center)
            HStack(spacing: LofiMetric.gap) {
                Button("Paste Script", action: paste)
                    .buttonStyle(NotchButtonStyle(isProminent: true))
                Button("Write in Settings", action: { model.openSettings(showing: .teleprompter) })
                    .buttonStyle(NotchButtonStyle())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var message: String {
        clipboardHadNoText
            ? "The clipboard has no text. Copy your script, then paste again."
            : "No script yet. Copy your text and paste it here."
    }
}

/// Pasting over a loaded script cannot be undone, so it asks first.
struct TeleprompterReplacePrompt: View {
    @Environment(\.lofi) private var theme
    let wordCount: Int
    let replace: () -> Void
    let keep: () -> Void

    var body: some View {
        VStack(spacing: LofiMetric.gap) {
            Text("Replace your script with the \(wordCount) words on the clipboard?")
                .font(LofiFont.label(13, weight: .regular))
                .foregroundStyle(theme.text)
                .multilineTextAlignment(.center)
            HStack(spacing: LofiMetric.gap) {
                Button("Replace", action: replace)
                    .buttonStyle(NotchButtonStyle(isProminent: true))
                Button("Keep Mine", action: keep)
                    .buttonStyle(NotchButtonStyle())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
