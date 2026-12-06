import Foundation

/// A change of the output volume, as the notch shows it.
struct VolumeEvent: Equatable {
    /// 0 to 1.
    let level: Double
    let isMuted: Bool

    var isSilent: Bool { isMuted || level <= 0 }

    var percent: Int { Int((level * 100).rounded()) }

    /// More waves for more volume, like the menu bar's own speaker.
    var systemImage: String {
        if isSilent { return "speaker.slash.fill" }
        if level < 1.0 / 3 { return "speaker.wave.1.fill" }
        return level < 2.0 / 3 ? "speaker.wave.2.fill" : "speaker.wave.3.fill"
    }
}

/// Turns volume readings into events. Pure: the first reading only sets the baseline (so starting to
/// listen, or switching to another output device, announces nothing), and CoreAudio's repeated callbacks
/// for one change become one event.
struct VolumeEventDetector: Equatable {
    /// Smaller than a quarter step of the volume keys (1/64), larger than float noise.
    private static let smallestChange = 0.004

    private var last: OutputVolume?
    private(set) var event: VolumeEvent?

    mutating func consume(_ volume: OutputVolume) {
        defer { last = volume }
        guard let last else {
            event = nil
            return
        }
        let hasChanged = abs(volume.level - last.level) >= Self.smallestChange || volume.isMuted != last.isMuted
        event = hasChanged ? VolumeEvent(level: volume.level, isMuted: volume.isMuted) : nil
    }

    /// The next reading is a new baseline: it comes from another device.
    mutating func forgetBaseline() {
        last = nil
        event = nil
    }
}
