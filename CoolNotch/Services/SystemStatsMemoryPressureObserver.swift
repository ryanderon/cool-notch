import Dispatch
import Observation

nonisolated enum MemoryPressureLevel: Comparable, Sendable {
    case normal
    case warning
    case critical

    /// One event can carry several flags; the most severe one is the level the Mac is at.
    init(_ event: DispatchSource.MemoryPressureEvent) {
        if event.contains(.critical) {
            self = .critical
        } else if event.contains(.warning) {
            self = .warning
        } else {
            self = .normal
        }
    }
}

/// The system's memory pressure level, from the kernel's memory-pressure dispatch source: it fires only when
/// the level changes, so there is no polling. The source cannot be asked for the level at the moment it is
/// created, so `level` reads normal until the first change arrives. Listens only between `start()` and `stop()`.
@Observable
final class SystemStatsMemoryPressureObserver {
    private(set) var level = MemoryPressureLevel.normal

    @ObservationIgnored private var source: (any DispatchSourceMemoryPressure)?

    var isRunning: Bool { source != nil }

    func start() {
        guard source == nil else { return }
        let source = DispatchSource.makeMemoryPressureSource(eventMask: .all, queue: .main)
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated { self?.readLevel() }
        }
        source.activate()
        self.source = source
    }

    func stop() {
        source?.cancel()
        source = nil
        level = .normal
    }

    private func readLevel() {
        guard let source else { return }
        level = MemoryPressureLevel(source.data)
    }
}
