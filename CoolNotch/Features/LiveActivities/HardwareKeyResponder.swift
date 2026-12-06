import Foundation

/// The three things the hardware keys adjust.
struct HardwareControls {
    var volume: any VolumeControl = OutputVolumeControl()
    var display: any LevelControl = DisplayBrightnessControl()
    var keyboard: any LevelControl = KeyboardBacklightControl()
}

/// Decides what a hardware key press does when CoolNotch stands in for macOS: it moves the level one
/// step and says what the notch should show. A press it cannot serve (no such control, Option held to
/// open System Settings, the change refused) is left to macOS, so a key never goes dead.
struct HardwareKeyResponder {
    let controls: HardwareControls

    /// What to show for `press`; nil leaves the press to macOS. A release changes nothing, but is taken
    /// together with its press so macOS never sees half of a key stroke.
    func activity(for press: HardwareKeyPress) -> LiveActivity? {
        guard !press.opensSystemSettings else { return nil }
        do {
            switch press.key {
            case .volumeUp, .volumeDown, .mute:
                return try volumeActivity(for: press)
            case .brightnessUp, .brightnessDown:
                return try brightnessActivity(for: press, target: .display, control: controls.display)
            case .backlightUp, .backlightDown:
                return try brightnessActivity(for: press, target: .keyboard, control: controls.keyboard)
            }
        } catch {
            // The control is gone or refused the change: macOS gets the key and does what it always did.
            return nil
        }
    }

    private func volumeActivity(for press: HardwareKeyPress) throws(LevelControlError) -> LiveActivity? {
        let volume = controls.volume
        guard let level = volume.level else { return nil }
        let wasMuted = volume.isMuted == true
        guard press.isDown else { return .volume(VolumeEvent(level: level, isMuted: wasMuted)) }
        guard let direction = press.key.direction else {
            try volume.setMuted(!wasMuted)
            return .volume(VolumeEvent(level: level, isMuted: !wasMuted))
        }
        // Turning the volume up is how a muted Mac is usually unmuted; turning it down keeps it quiet.
        let staysMuted = wasMuted && direction == .down
        if wasMuted && !staysMuted {
            try volume.setMuted(false)
        }
        let next = LevelStep.level(after: level, direction: direction, isFine: press.isFine)
        try volume.setLevel(next)
        return .volume(VolumeEvent(level: next, isMuted: staysMuted))
    }

    private func brightnessActivity(
        for press: HardwareKeyPress,
        target: BrightnessEvent.Target,
        control: any LevelControl
    ) throws(LevelControlError) -> LiveActivity? {
        guard let level = control.level, let direction = press.key.direction else { return nil }
        guard press.isDown else { return .brightness(BrightnessEvent(target: target, level: level)) }
        let next = LevelStep.level(after: level, direction: direction, isFine: press.isFine)
        try control.setLevel(next)
        return .brightness(BrightnessEvent(target: target, level: next))
    }
}
