import Foundation

/// The keys CoolNotch can take over from macOS so its own display replaces the system one.
enum HardwareKey: Equatable {
    case volumeUp
    case volumeDown
    case mute
    case brightnessUp
    case brightnessDown
    case backlightUp
    case backlightDown

    /// The `NX_KEYTYPE_*` codes from `<IOKit/hidsystem/ev_keymap.h>`.
    init?(auxiliaryKeyCode: Int) {
        switch auxiliaryKeyCode {
        case 0: self = .volumeUp
        case 1: self = .volumeDown
        case 2: self = .brightnessUp
        case 3: self = .brightnessDown
        case 7: self = .mute
        case 21: self = .backlightUp
        case 22: self = .backlightDown
        default: return nil
        }
    }

    /// Which way the key moves its level; nil for mute, which is a switch.
    var direction: LevelStep.Direction? {
        switch self {
        case .volumeUp, .brightnessUp, .backlightUp: .up
        case .volumeDown, .brightnessDown, .backlightDown: .down
        case .mute: nil
        }
    }
}

/// The Option and Shift keys, as far as the hardware keys care.
struct HardwareKeyModifiers: Equatable {
    var isOptionDown = false
    var isShiftDown = false
}

/// One press or release of a hardware key.
struct HardwareKeyPress: Equatable {
    /// `NX_SUBTYPE_AUX_CONTROL_BUTTONS`: the subtype of the system-defined events that carry these keys.
    static let eventSubtype = 8

    let key: HardwareKey
    /// False for the release that follows every press. A held key repeats as further presses.
    let isDown: Bool
    let modifiers: HardwareKeyModifiers

    init(key: HardwareKey, isDown: Bool = true, modifiers: HardwareKeyModifiers = HardwareKeyModifiers()) {
        self.key = key
        self.isDown = isDown
        self.modifiers = modifiers
    }

    /// Decodes `data1` of such an event: the key code sits in the high 16 bits, and the second-lowest byte
    /// says pressed (0xA) or released (0xB).
    init?(data1: Int, modifiers: HardwareKeyModifiers) {
        guard let key = HardwareKey(auxiliaryKeyCode: (data1 & 0xFFFF_0000) >> 16) else { return nil }
        let state = (data1 & 0xFF00) >> 8
        guard state == 0xA || state == 0xB else { return nil }
        self.init(key: key, isDown: state == 0xA, modifiers: modifiers)
    }

    /// Option and Shift together ask for a quarter of a step, as they do in macOS.
    var isFine: Bool { modifiers.isOptionDown && modifiers.isShiftDown }

    /// Option alone opens the matching pane of System Settings. That stays with macOS.
    var opensSystemSettings: Bool { modifiers.isOptionDown && !modifiers.isShiftDown }
}

/// The grid a level moves on: 16 steps from empty to full, or 64 when stepping finely.
enum LevelStep {
    enum Direction {
        case up
        case down
    }

    static let stepCount = 16.0
    static let fineStepCount = 64.0

    /// The next grid line in `direction`. A level between two lines (set with a slider) first lands on the
    /// nearest line that way, so the keys always end on the same sixteen values macOS uses.
    static func level(after level: Double, direction: Direction, isFine: Bool) -> Double {
        let steps = isFine ? fineStepCount : stepCount
        let position = min(max(level, 0), 1) * steps
        // Float levels come back a hair off their grid line; the tolerance keeps that from costing a step.
        let tolerance = 0.001
        let target = switch direction {
        case .up: (position + tolerance).rounded(.down) + 1
        case .down: (position - tolerance).rounded(.up) - 1
        }
        return min(max(target, 0), steps) / steps
    }
}

/// A change of the display or keyboard brightness made with the hardware keys.
struct BrightnessEvent: Equatable {
    enum Target: Equatable {
        case display
        case keyboard
    }

    let target: Target
    /// 0 to 1.
    let level: Double

    var percent: Int { Int((level * 100).rounded()) }

    var systemImage: String {
        switch target {
        case .display: level < 0.5 ? "sun.min.fill" : "sun.max.fill"
        case .keyboard: level < 0.5 ? "light.min" : "light.max"
        }
    }
}
