import Foundation
import Observation

/// Turns modules on and off as their settings change, so a disabled module has no listener, store, or timer.
/// Each loop lives for the app's lifetime and only wakes when the settings it reads change.
extension AppModel {
    func startLifecycleObservations() {
        let general = settings.general
        let liveActivities = settings.liveActivities
        let nook = settings.nook
        let appRules = settings.appRules
        lifecycleObservations = [
            Task { [weak self] in
                for await hasRules in Observations({ !appRules.rules.isEmpty }) {
                    if hasRules {
                        self?.frontmostApp.start()
                    } else {
                        self?.frontmostApp.stop()
                    }
                }
            },
            Task { [weak self] in
                for await _ in Observations({ [weak self] in self?.appRuleEffect }) {
                    self?.updateScreenContext()
                }
            },
            Task { [weak self] in
                for await _ in Observations({ NotchPlacementRules(general: general) }) {
                    self?.updatePlacement()
                }
            },
            Task { [weak self] in
                for await _ in Observations({ CoordinatorRules(liveActivities: liveActivities, nook: nook) }) {
                    self?.coordinator.settingsDidChange()
                }
            },
            Task { [weak self] in
                for await players in Observations({
                    let isNeeded = liveActivities.isKindEnabled(.media) || nook.isWidgetEnabled(.mediaPlayer)
                        || general.demoMode
                    return isNeeded ? general.mediaPlayers : []
                }) {
                    self?.updateMediaService(players: players)
                }
            },
            Task { [weak self] in
                for await isUserPresent in Observations({ [weak self] in self?.session.isUserPresent ?? false }) {
                    self?.media.isBrowserPollingAllowed = isUserPresent
                }
            },
            Task { [weak self] in
                for await isNeeded in Observations({ [weak self] in
                    guard let self else { return false }
                    return nook.isEnabled && nook.isWidgetEnabled(.clipboard) && session.isUserPresent
                }) {
                    self?.updateClipboardWatching(isNeeded: isNeeded)
                }
            },
            Task { [weak self] in
                // The Calendar tab needs the store even when neither the widget nor the live activity is on;
                // it is released again when the tab closes.
                for await needsCalendar in Observations({ [weak self] in
                    nook.isWidgetEnabled(.calendar) || liveActivities.isKindEnabled(.calendar)
                        || self?.coordinator.presentation == .open(.calendar)
                }) {
                    self?.updateCalendarService(isNeeded: needsCalendar)
                }
            },
            Task { [weak self] in
                for await _ in Observations({ CalendarFilterOptions(nook: nook) }) {
                    self?.calendar.reload()
                }
            }
        ] + teleprompterLifecycleObservations() + pulseLifecycleObservations() + claudeLifecycleObservations()
            + companionLifecycleObservations()
    }

    /// Demo mode shows a sample track instead of listening to any player.
    private func updateMediaService(players: Set<MediaPlayerGroup>) {
        media.stop()
        coordinator.end(.media)
        if settings.general.demoMode {
            media.apply(.playing(DemoContent.nowPlaying(at: Date())), artwork: DemoContent.artwork())
        } else if !players.isEmpty {
            media.start(players)
        }
    }

    /// Turning the widget off also forgets the history, which only ever lives in memory.
    private func updateClipboardWatching(isNeeded: Bool) {
        if isNeeded {
            pasteboardWatcher.contentDidChange = { [weak self] in self?.clipboard.record($0) }
            pasteboardWatcher.start()
        } else {
            pasteboardWatcher.stop()
            if !settings.nook.isWidgetEnabled(.clipboard) {
                clipboard.removeAll()
            }
        }
    }

    private func updateCalendarService(isNeeded: Bool) {
        if isNeeded {
            calendar.start()
        } else {
            calendar.stop()
            coordinator.end(.calendar)
        }
    }
}

/// The settings that change which live activity may be shown, observed as one value.
struct CoordinatorRules: Equatable {
    let isEnabled: Bool
    let hideOnNonNotched: Bool
    let quickPeek: Bool
    let enabledKinds: Set<LiveActivityKind>
    let visibleInFullscreen: Set<LiveActivityKind>
    let isNookEnabled: Bool

    init(liveActivities: LiveActivitySettings, nook: NookSettings) {
        isEnabled = liveActivities.isEnabled
        hideOnNonNotched = liveActivities.hideOnNonNotched
        quickPeek = liveActivities.quickPeek
        enabledKinds = liveActivities.enabledKinds
        visibleInFullscreen = liveActivities.visibleInFullscreen
        isNookEnabled = nook.isEnabled
    }
}
