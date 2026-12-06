import Foundation

/// What the eyes do on their own: blink, glance at the pet, get bored, and fall asleep. One timer drives all
/// of it; it exists only while the eyes are being watched and stops once they are asleep.
extension EyeTracker {
    private static let blinkIntervalRange: ClosedRange<TimeInterval> = 2.5...6
    private static let doubleBlinkChance = 0.3

    /// One randomized timer with generous tolerance; it also checks idleness, so no second timer is needed.
    func scheduleBlink() {
        blinkTimer?.invalidate()
        let interval = TimeInterval.random(in: Self.blinkIntervalRange)
        let timer = Timer(timeInterval: interval, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.blinkTimerDidFire() }
        }
        timer.tolerance = interval * 0.2
        RunLoop.main.add(timer, forMode: .common)
        blinkTimer = timer
    }

    func blinkTimerDidFire() {
        blinkTimer = nil
        // Leaving a password field without a click (Tab, Escape) is noticed here; permission granted while the
        // eyes were open starts the keyboard monitor here too.
        checkSecureInput()
        updateKeyboardMonitoring()
        let idleSeconds = Date().timeIntervalSince(lastCursorMove)
        if expression == nil {
            reactToIdleness(seconds: idleSeconds)
        }
        if expression == nil && settings.blinks {
            play(Double.random(in: 0..<1) < Self.doubleBlinkChance ? .doubleBlink : .blink)
        }
        if idleSeconds > 3, Bool.random(), let petLocation = glanceTarget?() {
            pointEyes(at: petLocation)
        }
        // Closed eyes have nothing left to do until the cursor moves again.
        if idlePhase != .asleep {
            scheduleBlink()
        }
    }

    /// Sleepy starts from the awake look, so it plays before the resting look switches to asleep.
    func reactToIdleness(seconds: TimeInterval) {
        let hour = Calendar.current.component(.hour, from: Date())
        let nextPhase = idlePhase.next(
            secondsSinceCursorMoved: seconds,
            sleepsWhenIdle: settings.sleepsWhenIdle,
            isLateNight: EyeIdlePhase.isLateNight(hour: hour)
        )
        guard nextPhase != idlePhase else { return }
        switch nextPhase {
        case .bored: play(.bored)
        case .asleep: play(.sleepy)
        case .awake: break
        }
        idlePhase = nextPhase
        showRestingLook()
    }
}
