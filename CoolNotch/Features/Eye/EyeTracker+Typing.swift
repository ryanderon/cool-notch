import Foundation

/// The keyboard side of the eyes: typing rhythm, and looking away from password fields. Both exist only while
/// the eyes are being watched; `stopTypingReactions()` is their stop point.
extension EyeTracker {
    private static let typingQuietDelay: Duration = .milliseconds(2_100)

    func stopTypingReactions() {
        keyboard.stop()
        typingQuiet?.cancel()
        secureInputCheck?.cancel()
        rhythm = TypingRhythm()
    }

    func updateKeyboardMonitoring() {
        if isMonitoring && settings.reactsToTyping {
            keyboard.start()
        } else {
            keyboard.stop()
        }
    }

    /// Typing counts as activity, so the eyes don't get bored or fall asleep while the cursor rests.
    func keyWasTyped(_ key: TypedKey) {
        lastCursorMove = Date()
        if idlePhase != .awake {
            wakeUp()
        }
        let reaction = rhythm.reaction(to: key, at: Date())
        scheduleTypingQuiet()
        guard let reaction, !isCoveringEyes else { return }
        if reaction == .focused {
            // The loop starts now only if nothing else is playing; a one-shot hands over when it ends.
            guard expression == nil || expression == .music || expression?.isBlink == true else { return }
        }
        play(reaction)
    }

    func scheduleTypingQuiet() {
        typingQuiet?.cancel()
        typingQuiet = Task { [weak self] in
            do {
                try await Task.sleep(for: Self.typingQuietDelay)
            } catch {
                return // Another key arrived.
            }
            self?.typingDidPause()
        }
    }

    func typingDidPause() {
        rhythm.settle(at: Date())
        guard !rhythm.isFast, expression == .focused else { return }
        stopExpression()
        resumeMusicIfPlaying()
    }

    /// A click may have focused a password field; Secure Input turns on a moment after the click.
    func scheduleSecureInputCheck() {
        secureInputCheck?.cancel()
        secureInputCheck = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(300))
            } catch {
                return // A newer click supersedes this one.
            }
            self?.checkSecureInput()
        }
    }

    func checkSecureInput() {
        let isActive = KeyboardActivityMonitor.isSecureInputActive
        guard isActive != isCoveringEyes else { return }
        isCoveringEyes = isActive
        if isActive {
            play(.coverEyes)
        } else {
            stopExpression()
            play(.wake)
        }
        showRestingLook()
    }
}
