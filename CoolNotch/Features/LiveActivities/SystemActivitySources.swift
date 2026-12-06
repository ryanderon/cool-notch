import Observation
import OSLog

/// Battery, Bluetooth, and the output volume feed live activities and the Eye's reactions. Each service is
/// installed only while its activity kind or the Eye needs it, so an unused source has no listener at all.
final class SystemActivitySources {
    private let coordinator: ActivityCoordinator
    private let liveActivities: LiveActivitySettings
    private let eye: EyeSettings
    private let power = PowerService()
    private let bluetooth = BluetoothService()
    private let volume = OutputVolumeService()
    private let keyTap = HardwareKeyTap()
    private let keyResponder = HardwareKeyResponder(controls: HardwareControls())
    private var batteryDetector = BatteryEventDetector()
    private var volumeDetector = VolumeEventDetector()

    /// Lives for the app's lifetime and only wakes when the enabled activity kinds or the Eye toggle change.
    private var settingsObservation: Task<Void, Never>?

    var batteryEventDidOccur: ((BatteryEvent) -> Void)?
    var bluetoothEventDidOccur: ((BluetoothDeviceEvent) -> Void)?

    init(coordinator: ActivityCoordinator, liveActivities: LiveActivitySettings, eye: EyeSettings) {
        self.coordinator = coordinator
        self.liveActivities = liveActivities
        self.eye = eye
    }

    private var needsPower: Bool { liveActivities.isKindEnabled(.battery) || eye.isEnabled }
    private var needsBluetooth: Bool { liveActivities.isKindEnabled(.bluetooth) || eye.isEnabled }

    func start() {
        power.snapshotDidChange = { [weak self] snapshot in self?.powerDidChange(snapshot) }
        bluetooth.deviceEventDidOccur = { [weak self] event in self?.bluetoothDidChange(event) }
        volume.volumeDidChange = { [weak self] reading in self?.volumeDidChange(reading) }
        volume.deviceDidChange = { [weak self] in self?.volumeDetector.forgetBaseline() }
        keyTap.keyPressed = { [weak self] press in self?.takes(press) ?? false }
        let liveActivities = liveActivities
        let eye = eye
        settingsObservation = Task { [weak self] in
            for await _ in Observations({
                [liveActivities.isKindEnabled(.battery), liveActivities.isKindEnabled(.bluetooth),
                 liveActivities.isKindEnabled(.volume), liveActivities.takesHardwareKeys, eye.isEnabled]
            }) {
                self?.updateRunningServices()
            }
        }
    }

    /// Whether the hardware keys are with CoolNotch right now. False while the setting is off, and while
    /// it is on but macOS has not been told to trust CoolNotch.
    var isTakingHardwareKeys: Bool { keyTap.isRunning }

    /// Starts and stops each source to match the settings. Also called when the app comes to the front,
    /// which is when a permission granted in System Settings can first be noticed without polling for it.
    func updateRunningServices() {
        if needsPower {
            power.start()
        } else {
            power.stop()
            batteryDetector = BatteryEventDetector()
        }
        if needsBluetooth {
            bluetooth.start()
        } else {
            bluetooth.stop()
        }
        if liveActivities.isKindEnabled(.volume) {
            volume.start()
        } else {
            volume.stop()
            volumeDetector.forgetBaseline()
        }
        updateKeyTap()
    }

    private func updateKeyTap() {
        guard liveActivities.takesHardwareKeys else {
            keyTap.stop()
            return
        }
        do {
            try keyTap.start()
        } catch {
            // Expected until the user grants the permission; Settings shows the state and the way there.
            Logger.services.info("Hardware keys stay with macOS: \(String(describing: error), privacy: .public)")
        }
    }

    /// Keeps a hardware key press from macOS when its level can be changed and shown here instead.
    private func takes(_ press: HardwareKeyPress) -> Bool {
        let kind: LiveActivityKind = switch press.key {
        case .volumeUp, .volumeDown, .mute: .volume
        case .brightnessUp, .brightnessDown, .backlightUp, .backlightDown: .brightness
        }
        guard coordinator.canPresent(kind), let activity = keyResponder.activity(for: press) else { return false }
        show(activity)
        return true
    }

    /// Volume and brightness share the same spot for a moment each; the newer one replaces the other.
    private func show(_ activity: LiveActivity) {
        coordinator.end(activity.kind == .volume ? .brightness : .volume)
        coordinator.post(activity, lifetime: .momentary)
    }

    private func volumeDidChange(_ reading: OutputVolume) {
        volumeDetector.consume(reading)
        guard let event = volumeDetector.event else { return }
        show(.volume(event))
    }

    private func powerDidChange(_ snapshot: PowerSourceSnapshot) {
        batteryDetector.consume(snapshot)
        guard let event = batteryDetector.event else { return }
        coordinator.post(.battery(event), lifetime: .transient)
        batteryEventDidOccur?(event)
    }

    private func bluetoothDidChange(_ event: BluetoothDeviceEvent) {
        coordinator.post(.bluetooth(event), lifetime: .transient)
        bluetoothEventDidOccur?(event)
    }
}
