import AppKit
import Observation

/// The pet and its sprites exist together, only while Pet is enabled; dropping this releases both.
struct PetCompanion {
    let store: PetStore
    let sprites: PetSpriteSheet
}

/// Owns every long-lived object and wires events into the coordinator. Views receive it through the environment.
@Observable
final class AppModel {
    let settings: SettingsStore
    let coordinator: ActivityCoordinator
    let session = SessionMonitor()
    let frontmostApp = FrontmostAppObserver()
    let media = MediaService()
    let countdown: CountdownTimer
    let calendar: CalendarService
    let tray: TrayStore
    @ObservationIgnored lazy var teleprompter = TeleprompterStore(document: .init(fileName: "teleprompter.json"))
    let pulse = SystemPulseMonitor()
    let claude = ClaudeHub()

    private(set) var placement: NotchPlacement?
    var petCompanion: PetCompanion?

    /// False while the panel is fully covered (e.g. by a fullscreen app); animations stop when false.
    var isPanelVisible = false

    @ObservationIgnored var openSettings: () -> Void = {}
    /// The pane the Settings window shows; set before opening it to land on a feature's own settings.
    var settingsPane: SettingsPane = .general
    @ObservationIgnored let updater = UpdaterService()
    @ObservationIgnored let trayThumbnails = TrayThumbnailCache()
    /// The drag over the notch and the tray's last notice; the tray actions live in `AppModel+Tray`.
    @ObservationIgnored let drops = DropSession()
    @ObservationIgnored lazy var eyeTracker = EyeTracker(
        settings: settings.eye,
        isVisibleToUser: { [weak self] in self?.areEyesWatched ?? false },
        isMusicPlaying: { [weak self] in self?.media.nowPlaying?.isPlaying == true }
    )
    @ObservationIgnored let clipboard = ClipboardStore()
    @ObservationIgnored let trayAssistant = TrayAssistant()
    @ObservationIgnored let pasteboardWatcher = PasteboardWatcher()
    @ObservationIgnored lazy var notes = NotesStore(document: LocalDocument(fileName: "notes.json"))
    @ObservationIgnored lazy var todos = TodoStore(document: LocalDocument(fileName: "todos.json"))
    @ObservationIgnored let petDocument = LocalDocument<PetState>(fileName: "pet.json")

    @ObservationIgnored private let screenObserver = ScreenObserver()
    @ObservationIgnored private let systemActivitySources: SystemActivitySources
    @ObservationIgnored var lifecycleObservations: [Task<Void, Never>] = []

    init(settings: SettingsStore) {
        self.settings = settings
        coordinator = ActivityCoordinator(settings: settings)
        countdown = CountdownTimer(preferences: settings.timer)
        calendar = CalendarService(nook: settings.nook)
        tray = TrayStore(document: LocalDocument(fileName: "tray.json"))
        systemActivitySources = SystemActivitySources(
            coordinator: coordinator, liveActivities: settings.liveActivities, eye: settings.eye
        )
    }

    var layout: NotchLayout? {
        placement.map {
            NotchLayout(notchSize: $0.geometry.notchFrame.size, settings: settings, appRuleEffect: appRuleEffect)
        }
    }

    /// What the rules for the app in front change right now.
    var appRuleEffect: AppRuleEffect {
        AppRuleEffect(frontmostBundleID: frontmostApp.bundleID, rules: settings.appRules.rules)
    }

    /// Width of the song title text while its banner is shown; nil when there is no banner.
    var trackTitleWidth: CGFloat? {
        guard coordinator.isShowingTrackTitle, let track = media.nowPlaying else { return nil }
        return TrackTitleBanner.textWidth(for: track)
    }

    /// Animations, the Eye, and the Pet only run while this is true.
    var isNotchVisibleToUser: Bool {
        placement != nil && isPanelVisible && session.isUserPresent && !appRuleEffect.hidesNotch
    }

    func start() {
        session.start()
        screenObserver.screensDidChange = { [weak self] in self?.updatePlacement() }
        screenObserver.start()
        updatePlacement()
        connectEvents()
        connectTeleprompterEvents()
        connectPulseEvents()
        connectClaudeEvents()
        systemActivitySources.start()
        eyeTracker.start()
        updater.start()
        startLifecycleObservations()
        trayCountDidChange(tray.items.count)
    }

    func updatePlacement() {
        let resolved = NotchPlacement.resolve(
            screens: screenObserver.currentScreens(),
            rules: NotchPlacementRules(general: settings.general)
        )
        if resolved != placement {
            placement = resolved
        }
        updateScreenContext()
    }

    func updateScreenContext() {
        coordinator.updateScreen(ScreenContext(
            hasNotch: placement?.geometry.kind == .notch,
            isFullscreenActive: placement?.isFullscreenActive ?? false,
            hidesActivities: appRuleEffect.hidesLiveActivities
        ))
    }

    /// Writes any debounced edits before the app quits.
    func flushPendingSaves() {
        notes.flushPendingSave()
        todos.flushPendingSave()
        tray.flushPendingSave()
        teleprompter.flushPendingSave()
        petCompanion?.store.flushPendingSave()
    }

    // MARK: Actions

    func openSettings(showing pane: SettingsPane) {
        settingsPane = pane
        openSettings()
    }

    func perform(_ command: MediaCommand) {
        media.perform(command)
    }

    // MARK: Event wiring

    private func connectEvents() {
        let coordinator = coordinator
        coordinator.activityActionRequested = { [weak self] activity in self?.performAction(for: activity) }
        media.playbackDidChange = { update in
            switch update {
            case .playing: coordinator.post(.media, lifetime: .ongoing)
            case .paused: coordinator.post(.media, lifetime: .transient)
            case .stopped: coordinator.end(.media)
            }
        }
        media.trackDidChange = { [weak self] in
            coordinator.mediaTrackChanged()
            self?.petCompanion?.store.musicTrackDidChange()
        }
        countdown.didFinish = {
            coordinator.post(.timerEnded, lifetime: .transient)
            coordinator.requestAttention(.signal)
        }
        calendar.eventIsStartingSoon = { coordinator.post(.calendar($0), lifetime: .transient) }
        updater.updateFound = { coordinator.post(.newUpdate(version: $0), lifetime: .ongoing) }
        tray.itemCountDidChange = { [weak self] in self?.trayCountDidChange($0) }
        session.systemWillSleep = { [weak self] in self?.petCompanion?.store.macWillSleep() }
        session.systemDidWake = { [weak self] in self?.petCompanion?.store.macDidWake() }
        eyeTracker.glanceTarget = { [weak self] in self?.petWingCenter }
        let eyeTracker = eyeTracker
        systemActivitySources.batteryEventDidOccur = { event in
            eyeTracker.react(with: EyeReactionQueue.expression(for: event.reason))
        }
        systemActivitySources.bluetoothEventDidOccur = { event in
            guard let reaction = EyeReactionQueue.expression(for: event) else { return }
            eyeTracker.react(with: reaction)
        }
    }

    /// Starts or stops the battery, Bluetooth, volume, and hardware key sources to match the settings and
    /// the permissions as they are now.
    func refreshSystemSources() {
        systemActivitySources.updateRunningServices()
    }

    private func performAction(for activity: LiveActivity) {
        switch activity {
        case .media:
            coordinator.open()
        case .claudeCode:
            coordinator.open(.claude)
        case .filesTray:
            coordinator.open(.tray)
        case .calendar:
            coordinator.open()
        case .newUpdate:
            coordinator.end(.newUpdate)
            updater.checkForUpdates()
        case .bluetooth, .battery, .timerEnded, .volume, .brightness:
            coordinator.end(activity.kind)
        }
    }

    private func trayCountDidChange(_ count: Int) {
        coordinator.updateTrayItemCount(count)
        if count > 0 {
            coordinator.post(.filesTray(itemCount: count), lifetime: .ongoing)
        } else {
            coordinator.end(.filesTray)
        }
    }

    /// Where the eyes glance when they look at the pet: the middle of the right wing.
    private var petWingCenter: CGPoint? {
        guard petCompanion != nil, let frame = placement?.geometry.notchFrame else { return nil }
        return CGPoint(x: frame.maxX + NotchLayout.companionWingWidth / 2, y: frame.midY)
    }
}

extension NotchPlacementRules {
    init(general: GeneralSettings) {
        self.init(
            fullscreenVisibility: general.showInFullscreen,
            isHandlerEnabled: general.handlerEnabled,
            handlerSize: general.handlerSize,
            notchFineTune: general.notchFineTune
        )
    }
}

extension NotchLayout {
    init(notchSize: CGSize, settings: SettingsStore, appRuleEffect: AppRuleEffect) {
        let hasPet = settings.pet.activeType != nil
        self.init(
            notchSize: notchSize,
            contentPadding: CGFloat(settings.general.contentPadding),
            nookWidgetWidths: settings.nook.enabledWidgets.map(\.width) + (hasPet ? [settings.pet.cardWidth] : []),
            showsDividers: settings.nook.showDividers,
            trayWidth: settings.shelf.trayWidth,
            dropAreaWidth: settings.shelf.dropAreaWidth,
            hasCompanionWings: (settings.eye.isShownWhenClosed || hasPet) && !appRuleEffect.hidesCompanions,
            liveActivityInsets: settings.liveActivities.insets
        )
    }
}
