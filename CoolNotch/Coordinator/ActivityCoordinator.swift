import Foundation
import Observation

/// Single source of truth for what the notch shows. Every event flows into this type,
/// and it decides the presentation; views and the window controller only react to it.
@Observable
final class ActivityCoordinator {
    /// How long the song title stays under the media live activity after a track change.
    static let trackTitleDuration: TimeInterval = 4
    /// Long enough for the glow's five beats, then it is cleared so nothing keeps animating.
    static let attentionDuration: TimeInterval = 3.4
    /// How long a momentary activity outlives the last change, about as long as the system's own volume HUD.
    static let momentaryDuration: TimeInterval = 1.8

    private(set) var presentation: NotchPresentation = .closed
    private(set) var isPointerInside = false
    private(set) var isTyping = false
    private(set) var isShowingTrackTitle = false
    private(set) var attention: AttentionPulse?

    /// Media play/pause, opening the updater, etc. are performed by the owner of the services.
    @ObservationIgnored var activityActionRequested: ((LiveActivity) -> Void)?

    private var openTab: NookTab?
    private var lastOpenedTab = NookTab.nook
    private var trayHasFiles = false
    private var isTeleprompterShown = false
    private var attentionDeadline: Date?
    private var isDropTargeted = false
    private var isLockedOpen = false
    private var activeInteractions = 0
    private var board = LiveActivityBoard()
    private var screen = ScreenContext()
    private var trackTitleDeadline: Date?

    /// Only exists while a transient activity or peek is pending; fires once at the next deadline.
    @ObservationIgnored private var deadlineTimer: Timer?

    private let settings: SettingsStore
    private let now: () -> Date

    init(settings: SettingsStore, now: @escaping () -> Date = Date.init) {
        self.settings = settings
        self.now = now
    }

    // MARK: Opening and closing

    /// Opening without naming a tab (hover, click, swipe) lands where the Tray settings say. The one
    /// exception is a permission request waiting in the notch: the Claude tab shows it in full, and it is
    /// what the user is reaching for. That detour is not remembered as the last tab.
    func open() {
        if case .liveActivity(let activity) = presentation, case .claudeCode(let status) = activity,
           status.isAnswerable, settings.nook.isEnabled {
            isTeleprompterShown = false
            openTab = .claude
            refresh()
            return
        }
        let policy = OpenTabPolicy(
            opensTrayWhenFilled: settings.shelf.opensTrayWhenFilled,
            remembersLastTab: settings.shelf.remembersLastTab
        )
        open(policy.tab(lastOpenedTab: lastOpenedTab, trayHasFiles: trayHasFiles))
    }

    func open(_ tab: NookTab) {
        guard tab == .tray || settings.nook.isEnabled else { return }
        // The teleprompter sits in the tab bar like any tab: choosing another one leaves it, so the nook
        // closing later goes back to the closed notch and not to the script.
        isTeleprompterShown = false
        openTab = tab
        lastOpenedTab = tab
        refresh()
    }

    func updateTrayItemCount(_ count: Int) {
        trayHasFiles = count > 0
    }

    /// An explicit close (swipe up, click on the close button) closes whatever is shown, the teleprompter
    /// included, and releases the typing lock.
    func close() {
        isLockedOpen = false
        isTeleprompterShown = false
        openTab = nil
        refresh()
    }

    // MARK: Teleprompter

    func showTeleprompter() {
        isTeleprompterShown = true
        openTab = nil
        refresh()
    }

    func hideTeleprompter() {
        isTeleprompterShown = false
        refresh()
    }

    // MARK: Attention

    func requestAttention(_ tone: AttentionPulse.Tone) {
        guard settings.theme.isGlowEnabled else { return }
        attention = AttentionPulse(id: UUID(), tone: tone)
        attentionDeadline = now().addingTimeInterval(Self.attentionDuration)
        refresh()
    }

    func toggleOpen() {
        if presentation.isOpen {
            close()
        } else {
            open()
        }
    }

    // MARK: Pointer and typing

    func pointerEntered() {
        isPointerInside = true
        // Hovering the teleprompter is how its controls are reached; opening the nook over it would hide them.
        if settings.general.alwaysOpenOnHover && !isTeleprompterShown {
            open()
        } else {
            refresh()
        }
    }

    func pointerExited() {
        isPointerInside = false
        closeIfPolicyAllows(\.closesOnPointerExit)
    }

    func clickedOutside() {
        closeIfPolicyAllows(\.closesOnClickOutside)
    }

    func switchedToAnotherApp() {
        closeIfPolicyAllows(\.closesOnAppSwitch)
    }

    func typingBegan() {
        isTyping = true
        if settings.general.lockWhileTyping {
            isLockedOpen = true
        }
    }

    func typingEnded() {
        isTyping = false
        closeIfAbandoned()
    }

    /// A game or chat in the nook keeps it open while the pointer wanders off; balanced by `interactionEnded()`.
    func interactionBegan() {
        activeInteractions += 1
    }

    func interactionEnded() {
        activeInteractions = max(activeInteractions - 1, 0)
        closeIfAbandoned()
    }

    private var closePolicy: NookClosePolicy {
        NookClosePolicy(
            behavior: settings.general.nookCloseBehavior,
            isHeld: isTyping || activeInteractions > 0,
            isLocked: isLockedOpen
        )
    }

    /// When the last reason to stay open ends while the pointer is already elsewhere, the nook closes then.
    private func closeIfAbandoned() {
        guard !isPointerInside else { return }
        closeIfPolicyAllows(\.closesOnPointerExit)
    }

    private func closeIfPolicyAllows(_ rule: KeyPath<NookClosePolicy, Bool>) {
        guard presentation.isOpen, closePolicy[keyPath: rule] else {
            refresh()
            return
        }
        openTab = nil
        refresh()
    }

    // MARK: Drag and drop

    func dragEntered() {
        isDropTargeted = true
        refresh()
    }

    func dragExited() {
        isDropTargeted = false
        refresh()
    }

    // MARK: Live activities

    func post(_ activity: LiveActivity, lifetime: ActivityLifetime) {
        guard settings.liveActivities.isKindEnabled(activity.kind) else { return }
        if settings.liveActivities.unhideAutomatically {
            board.unhide(activity.kind)
        }
        board.show(activity, expiresAt: expiry(for: lifetime))
        refresh()
    }

    /// Every song change shows the title briefly; a swiped-away media activity also peeks back
    /// when "show song change" is on.
    func mediaTrackChanged() {
        trackTitleDeadline = now().addingTimeInterval(Self.trackTitleDuration)
        if settings.liveActivities.showSongChange {
            board.peek(.media, until: inactivityDeadline())
        }
        refresh()
    }

    func end(_ kind: LiveActivityKind) {
        board.remove(kind)
        refresh()
    }

    func hideVisibleActivity() {
        guard case .liveActivity(let activity) = presentation else { return }
        board.hide(activity.kind)
        refresh()
    }

    /// Clicking a live activity always leads somewhere visible: its own action when interactive
    /// (tray tab, updater, dismiss), otherwise the nook. It never pauses music by surprise.
    func activityTapped() {
        guard case .liveActivity(let activity) = presentation, settings.liveActivities.isInteractive else {
            open()
            return
        }
        activityActionRequested?(activity)
    }

    // MARK: Environment

    func updateScreen(_ newScreen: ScreenContext) {
        guard newScreen != screen else { return }
        screen = newScreen
        refresh()
    }

    /// Re-evaluates after a settings change (enabled kinds, fullscreen rules) without any new event.
    func settingsDidChange() {
        refresh()
    }

    // MARK: Resolution

    private func refresh() {
        let currentTime = now()
        board.removeExpired(now: currentTime)
        if let deadline = trackTitleDeadline, deadline <= currentTime {
            trackTitleDeadline = nil
        }
        if let deadline = attentionDeadline, deadline <= currentTime {
            attentionDeadline = nil
            attention = nil
        }
        let resolved = resolvePresentation(at: currentTime)
        if resolved != presentation {
            presentation = resolved
        }
        let showsTitle = trackTitleDeadline != nil && resolved == .liveActivity(.media)
        if showsTitle != isShowingTrackTitle {
            isShowingTrackTitle = showsTitle
        }
        scheduleNextDeadline(from: currentTime)
    }

    private func resolvePresentation(at currentTime: Date) -> NotchPresentation {
        if isDropTargeted { return .dropArea }
        if let openTab { return .open(openTab) }
        if isTeleprompterShown { return .teleprompter }
        if let activity = currentActivity(at: currentTime) { return .liveActivity(activity) }
        return .closed
    }

    /// Whether an activity of this kind, posted now, would be on screen. The hardware keys ask before
    /// they keep a press from macOS: a level nobody can see must not replace the system's own display.
    func canPresent(_ kind: LiveActivityKind) -> Bool {
        guard !presentation.isExpanded, !isDropTargeted, allowedKinds.contains(kind) else { return false }
        return !board.isHidden(kind) || settings.liveActivities.unhideAutomatically
    }

    /// The kinds that may show on the current screen; empty while activities are off or hidden.
    private var allowedKinds: Set<LiveActivityKind> {
        let liveSettings = settings.liveActivities
        guard liveSettings.isEnabled, !screen.hidesActivities else { return [] }
        if !screen.hasNotch && liveSettings.hideOnNonNotched { return [] }
        return screen.isFullscreenActive
            ? liveSettings.enabledKinds.intersection(liveSettings.visibleInFullscreen)
            : liveSettings.enabledKinds
    }

    private func currentActivity(at currentTime: Date) -> LiveActivity? {
        let liveSettings = settings.liveActivities
        let allowedKinds = allowedKinds
        guard !allowedKinds.isEmpty else { return nil }
        if let visible = board.visibleActivity(now: currentTime, allowedKinds: allowedKinds) {
            return visible
        }
        guard isPointerInside && liveSettings.quickPeek else { return nil }
        return board.anyActivity(now: currentTime, allowedKinds: allowedKinds)
    }

    private func expiry(for lifetime: ActivityLifetime) -> Date? {
        switch lifetime {
        case .ongoing: nil
        case .transient: inactivityDeadline()
        case .momentary: now().addingTimeInterval(Self.momentaryDuration)
        }
    }

    private func inactivityDeadline() -> Date {
        now().addingTimeInterval(TimeInterval(settings.liveActivities.inactivityTimeout))
    }

    private func scheduleNextDeadline(from currentTime: Date) {
        deadlineTimer?.invalidate()
        deadlineTimer = nil
        let deadlines = [board.nextDeadline, trackTitleDeadline, attentionDeadline].compactMap { $0 }
        guard let deadline = deadlines.min() else { return }
        let interval = max(deadline.timeIntervalSince(currentTime), 0.05)
        let timer = Timer(timeInterval: interval, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        timer.tolerance = max(interval * 0.1, 0.1)
        RunLoop.main.add(timer, forMode: .common)
        deadlineTimer = timer
    }
}
