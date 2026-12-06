import AppKit
import Observation

/// Drives every visible eye. The global mouse monitor and the blink timer exist only while at least one eye
/// is on screen and the user can see it (not locked, asleep, or covered by a fullscreen app).
/// A still mouse costs nothing; a moving one is processed at most 30 times per second.
///
/// Expressions play over the resting look: one-shots end on their own after their duration, and the music
/// loop ends when playback stops or the eyes are hidden.
final class EyeTracker {
    private static let minimumUpdateInterval: TimeInterval = 1.0 / 30

    let settings: EyeSettings
    private let isVisibleToUser: @MainActor @Sendable () -> Bool
    private let isMusicPlaying: @MainActor @Sendable () -> Bool
    private var eyes: [ObjectIdentifier: EyeLayerView] = [:]
    private var gazes: [ObjectIdentifier: CGVector] = [:]
    private var mouseMonitor: Any?
    var blinkTimer: Timer?
    private var lastUpdate: TimeInterval = 0
    var lastCursorMove = Date()
    var idlePhase = EyeIdlePhase.awake
    private(set) var expression: EyeExpression?
    private var reactions = EyeReactionQueue()
    /// The stop point of a one-shot expression.
    private var expressionEnd: Task<Void, Never>?
    let keyboard = KeyboardActivityMonitor()
    var rhythm = TypingRhythm()
    /// The stop point of the focused loop: fires once the keyboard has been quiet for a moment.
    var typingQuiet: Task<Void, Never>?
    var secureInputCheck: Task<Void, Never>?
    var isCoveringEyes = false

    /// A still look held for as long as its cause lasts (see `EyeMood`); changing it only redraws the eyes.
    var mood = EyeMood.calm {
        didSet {
            if mood != oldValue {
                showRestingLook()
            }
        }
    }

    /// Live for the app's lifetime; they wake only when Eye is toggled, visibility (lock, sleep, occlusion)
    /// changes, or music starts or stops.
    private var observations: [Task<Void, Never>] = []

    /// Set when both Eye and Pet are on: the eyes occasionally glance toward the pet's wing.
    var glanceTarget: (() -> CGPoint?)?

    init(
        settings: EyeSettings,
        isVisibleToUser: @escaping @MainActor @Sendable () -> Bool,
        isMusicPlaying: @escaping @MainActor @Sendable () -> Bool
    ) {
        self.settings = settings
        self.isVisibleToUser = isVisibleToUser
        self.isMusicPlaying = isMusicPlaying
    }

    var isMonitoring: Bool { mouseMonitor != nil }

    func start() {
        let settings = settings
        let isVisibleToUser = isVisibleToUser
        let isMusicPlaying = isMusicPlaying
        observations = [
            Task { [weak self] in
                for await _ in Observations({ settings.isEnabled && isVisibleToUser() }) {
                    self?.updateMonitoring()
                }
            },
            Task { [weak self] in
                for await _ in Observations({ isMusicPlaying() }) {
                    self?.musicDidChange()
                }
            },
            Task { [weak self] in
                for await _ in Observations({ settings.reactsToTyping }) {
                    self?.updateKeyboardMonitoring()
                }
            }
        ]
        keyboard.keyWasTyped = { [weak self] key in self?.keyWasTyped(key) }
    }

    func register(_ eye: EyeLayerView) {
        let id = ObjectIdentifier(eye)
        eyes[id] = eye
        updateMonitoring()
        pointEyes(at: NSEvent.mouseLocation)
        if let expression, expression.repeats {
            play(expression, on: eye)
        }
    }

    func unregister(_ eye: EyeLayerView) {
        eyes[ObjectIdentifier(eye)] = nil
        gazes[ObjectIdentifier(eye)] = nil
        updateMonitoring()
    }

    /// Plays an expression on every eye. Ignored while the eyes aren't visible, so nothing runs unseen.
    func play(_ newExpression: EyeExpression) {
        guard isMonitoring else { return }
        expressionEnd?.cancel()
        expression = newExpression
        eyes.values.forEach { play(newExpression, on: $0) }
        guard !newExpression.repeats else { return }
        let duration = EyeTimeline.animationDuration(of: newExpression)
        expressionEnd = Task { [weak self] in
            do {
                try await Task.sleep(for: .seconds(duration))
            } catch {
                return // Replaced by a newer expression, or the eyes were hidden.
            }
            self?.expressionDidEnd()
        }
    }

    /// A reaction to something on the Mac. While the eyes are hidden it waits until they are back. Two causes
    /// of the same reaction at once (Claude asks for permission, and the notch glows for it) play it once.
    func react(with reaction: EyeExpression) {
        guard expression != reaction else { return }
        if isMonitoring {
            play(reaction)
        } else {
            reactions.hold(reaction, at: Date())
        }
    }

    private func play(_ expression: EyeExpression, on eye: EyeLayerView) {
        let frames = EyeTimeline.frames(of: expression, side: eye.side, resting: restingAppearance(for: eye))
        eye.play(frames, duration: EyeTimeline.animationDuration(of: expression), repeats: expression.repeats)
    }

    /// A one-shot that interrupted a typing sprint hands back to the focused loop.
    private func expressionDidEnd() {
        expression = nil
        if rhythm.isFast && !isCoveringEyes {
            play(.focused)
        } else {
            resumeMusicIfPlaying()
        }
    }

    func stopExpression() {
        expressionEnd?.cancel()
        expression = nil
        eyes.values.forEach { $0.stopExpression() }
    }

    private func musicDidChange() {
        if isMusicPlaying() {
            guard expression == nil else { return }
            resumeMusicIfPlaying()
        } else if expression == .music {
            stopExpression()
        }
    }

    func resumeMusicIfPlaying() {
        if isMusicPlaying() && !isCoveringEyes {
            play(.music)
        }
    }

    private func updateMonitoring() {
        if !eyes.isEmpty && settings.isEnabled && isVisibleToUser() {
            startMonitoring()
        } else {
            stopMonitoring()
        }
    }

    private func startMonitoring() {
        guard mouseMonitor == nil else { return }
        // Idle time only counts while the eyes are watched; otherwise they would fall asleep the moment they
        // appear after being hidden for a while.
        lastCursorMove = Date()
        idlePhase = .awake
        // Mouse-moved events don't require Accessibility permission (only key events would).
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged, .leftMouseDown]) { [weak self] event in
            let timestamp = event.timestamp
            let isClick = event.type == .leftMouseDown
            MainActor.assumeIsolated {
                if isClick {
                    self?.scheduleSecureInputCheck()
                } else {
                    self?.cursorDidMove(at: timestamp)
                }
            }
        }
        scheduleBlink()
        updateKeyboardMonitoring()
        checkSecureInput()
        if let reaction = reactions.take(at: Date()) {
            play(reaction)
        } else {
            resumeMusicIfPlaying()
        }
    }

    private func stopMonitoring() {
        if let mouseMonitor {
            NSEvent.removeMonitor(mouseMonitor)
        }
        mouseMonitor = nil
        blinkTimer?.invalidate()
        blinkTimer = nil
        stopTypingReactions()
        stopExpression()
    }

    private func cursorDidMove(at timestamp: TimeInterval) {
        guard timestamp - lastUpdate >= Self.minimumUpdateInterval else { return }
        lastUpdate = timestamp
        lastCursorMove = Date()
        if idlePhase != .awake {
            wakeUp()
        }
        pointEyes(at: NSEvent.mouseLocation)
    }

    /// Any cursor movement ends boredom or sleep; the blink timer, stopped while asleep, starts again.
    func wakeUp() {
        let wasAsleep = idlePhase == .asleep
        idlePhase = .awake
        if expression == .bored || expression == .sleepy {
            stopExpression()
        }
        showRestingLook()
        if wasAsleep {
            play(.wake)
        }
        if blinkTimer == nil {
            scheduleBlink()
        }
    }

    func pointEyes(at target: CGPoint) {
        for (id, eye) in eyes {
            guard let center = eye.centerOnScreen else { continue }
            gazes[id] = PupilMath.offset(eyeCenter: center, target: target, maxOffset: 1)
            eye.show(restingAppearance(for: eye))
        }
    }

    func showRestingLook() {
        eyes.values.forEach { $0.show(restingAppearance(for: $0)) }
    }

    /// Gaze from the cursor, flipped to the design's y-down space; closed eyes ignore the cursor.
    private func restingAppearance(for eye: EyeLayerView) -> EyeAppearance {
        if isCoveringEyes { return .covered }
        guard idlePhase != .asleep else { return .asleep }
        let gaze = gazes[ObjectIdentifier(eye)] ?? .zero
        return mood.applied(to: EyeAppearance(gazeX: gaze.dx, gazeY: -gaze.dy))
    }
}
