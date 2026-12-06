import Foundation
import Observation

extension AppModel {
    /// Wires Pulse events into the coordinator. Called once from `start()`.
    func connectPulseEvents() {
        let coordinator = coordinator
        pulse.thermalObserver.levelDidChange = { previous, current in
            guard ThermalGlowRule.shouldGlow(from: previous, to: current) else { return }
            coordinator.requestAttention(.signal)
        }
    }

    /// Loops that turn Pulse's two event listeners on and off as settings change; they live for the app's
    /// lifetime. The sampling timer is not here: the widget owns it and stops it when it leaves the screen.
    func pulseLifecycleObservations() -> [Task<Void, Never>] {
        let pulseSettings = settings.pulse
        let nook = settings.nook
        return [
            Task { [weak self] in
                // The thermal listener exists only while the glow setting is on; turning it off removes it.
                for await glowsWhenHot in Observations({ pulseSettings.glowsWhenHot }) {
                    self?.updateThermalObserver(isNeeded: glowsWhenHot)
                }
            },
            Task { [weak self] in
                // Pressure changes are rare events, so the level can only be current when the widget opens
                // if the source has been listening since the widget was enabled.
                for await isWidgetEnabled in Observations({ nook.isWidgetEnabled(.pulse) }) {
                    self?.updateMemoryPressureObserver(isNeeded: isWidgetEnabled)
                }
            }
        ]
    }

    private func updateThermalObserver(isNeeded: Bool) {
        if isNeeded {
            pulse.thermalObserver.start()
        } else {
            pulse.thermalObserver.stop()
        }
    }

    private func updateMemoryPressureObserver(isNeeded: Bool) {
        if isNeeded {
            pulse.memoryPressure.start()
        } else {
            pulse.memoryPressure.stop()
        }
    }
}
