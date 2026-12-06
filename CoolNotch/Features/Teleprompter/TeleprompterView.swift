import SwiftUI

/// The script scrolling under the camera: controls in the bar row beside the hardware notch, the text below.
/// Exists only while the teleprompter presentation is shown.
struct TeleprompterView: View {
    private enum Stage: Equatable {
        case replacePrompt
        case empty
        case reading
    }

    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let layout: NotchLayout
    /// What the last press of "Paste Script" found; nil once it has been dealt with.
    @State private var pasteOutcome: TeleprompterPasteOutcome?

    private var store: TeleprompterStore { model.teleprompter }

    var body: some View {
        VStack(spacing: 0) {
            TeleprompterBar(layout: layout, canPlay: canPlay, paste: pasteFromClipboard)
            ZStack { stageContent }
                .frame(height: NotchLayout.teleprompterSize.height)
                .animation(reduceMotion ? .smooth(duration: 0.2) : .notchTab, value: stage)
        }
        .task(id: store.phase) { await countDownOneSecond() }
        .onChange(of: model.isNotchVisibleToUser) { _, isVisible in
            if !isVisible {
                store.phase = store.phase.interrupted
            }
        }
        .onDisappear { store.phase = store.phase.interrupted }
    }

    private var stage: Stage {
        if case .confirmReplacing = pasteOutcome { return .replacePrompt }
        return store.script.isBlank ? .empty : .reading
    }

    /// The messages are plain SwiftUI and may scale in; the reading stage hosts a Core Animation layer,
    /// which SwiftUI can only fade.
    @ViewBuilder
    private var stageContent: some View {
        if case .confirmReplacing(let pasted) = pasteOutcome {
            TeleprompterReplacePrompt(wordCount: pasted.wordCount) {
                store.replaceScript(pasted)
                pasteOutcome = nil
            } keep: {
                pasteOutcome = nil
            }
            .transition(messageTransition)
        } else if store.script.isBlank {
            TeleprompterEmptyState(clipboardHadNoText: pasteOutcome == .clipboardHasNoText, paste: pasteFromClipboard)
                .transition(messageTransition)
        } else {
            TeleprompterReadingStage(clipboardHadNoText: pasteOutcome == .clipboardHasNoText)
                .transition(.opacity)
        }
    }

    private var messageTransition: AnyTransition {
        reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.94))
    }

    private var canPlay: Bool {
        if case .confirmReplacing = pasteOutcome { return false }
        return !store.script.isBlank
    }

    /// The clipboard is read here, once per press, and nowhere else.
    private func pasteFromClipboard() {
        let outcome = TeleprompterPasteOutcome(
            clipboard: NSPasteboard.general.string(forType: .string), current: store.script
        )
        if case .replace(let pasted) = outcome {
            store.replaceScript(pasted)
            pasteOutcome = nil
        } else {
            store.phase = store.phase.interrupted
            pasteOutcome = outcome
        }
    }

    /// One step of the 3-2-1 countdown: it sleeps a second, then moves the phase on, and the new phase
    /// restarts this task for the next step. Stop point: it sleeps only while the phase is `.countingDown`,
    /// so it ends after three steps, or sooner when play is pressed again or the panel goes away, because
    /// either one cancels the task.
    private func countDownOneSecond() async {
        guard case .countingDown = store.phase else { return }
        do {
            try await Task.sleep(for: .seconds(1), tolerance: .milliseconds(100))
        } catch {
            return // Cancelled: the phase changed or the view is gone.
        }
        store.phase = store.phase.ticked
    }
}

/// The scrolling text with the countdown and the short notices drawn over it.
private struct TeleprompterReadingStage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let clipboardHadNoText: Bool

    private var store: TeleprompterStore { model.teleprompter }
    private var settings: TeleprompterSettings { model.settings.teleprompter }

    var body: some View {
        TeleprompterReel(state: reelState, store: store)
            .opacity(secondsLeft == nil ? 1 : 0.2)
            .overlay { countdown }
            .overlay(alignment: .bottom) {
                notice
                    .font(LofiFont.label(12))
                    .scaleEffect(x: mirrorScale)
                    .padding(.bottom, 10)
            }
            // One spring per second of the countdown, and one as it gives way to the text. Stop point: the
            // value only changes while the phase is `.countingDown`, which lasts three steps at most.
            .animation(reduceMotion ? .smooth(duration: 0.2) : .notchTab, value: secondsLeft)
            .animation(.smooth(duration: 0.2), value: store.phase == .finished)
    }

    /// Each digit pops in over the one before it. The digit is plain SwiftUI text, so it can scale.
    @ViewBuilder
    private var countdown: some View {
        if let secondsLeft {
            Text("\(secondsLeft)")
                .font(LofiFont.counter(48, weight: .semibold))
                .foregroundStyle(theme.accent)
                .scaleEffect(x: mirrorScale)
                .accessibilityLabel("Starting in \(secondsLeft)")
                .id(secondsLeft)
                .transition(reduceMotion ? .opacity : .asymmetric(
                    insertion: .scale(scale: 0.4).combined(with: .opacity),
                    removal: .scale(scale: 1.4).combined(with: .opacity)
                ))
        }
    }

    @ViewBuilder
    private var notice: some View {
        if clipboardHadNoText {
            Text("The clipboard has no text. Copy your script, then paste again.")
                .foregroundStyle(theme.signal)
                .transition(.opacity)
        } else if store.phase == .finished {
            Text("End of script")
                .foregroundStyle(theme.muted)
                .transition(.opacity)
        }
    }

    private var secondsLeft: Int? {
        if case .countingDown(let secondsLeft) = store.phase { return secondsLeft }
        return nil
    }

    /// The countdown and notices are read off the same mirror as the script.
    private var mirrorScale: CGFloat { settings.isMirrored ? -1 : 1 }

    /// A covered panel or an absent reader holds the text even before the phase catches up.
    private var reelState: TeleprompterReelState {
        let phase = model.isNotchVisibleToUser ? store.phase : store.phase.interrupted
        return TeleprompterReelState(
            text: store.script.text,
            wordCount: store.script.wordCount,
            fontSize: CGFloat(settings.fontSize),
            wordsPerMinute: settings.wordsPerMinute,
            isMirrored: settings.isMirrored,
            pausesOnHover: settings.pausesOnHover,
            motion: phase.motion,
            focusColor: NSColor(theme.text).cgColor,
            restColor: NSColor(theme.muted).cgColor
        )
    }
}
