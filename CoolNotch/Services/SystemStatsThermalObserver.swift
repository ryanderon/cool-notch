import Foundation

/// `ProcessInfo.ThermalState` as an ordered value, so "did it get hotter" is a plain comparison.
nonisolated enum ThermalLevel: Int, Comparable, Sendable {
    case nominal
    case fair
    case serious
    case critical

    init(_ state: ProcessInfo.ThermalState) {
        switch state {
        case .nominal: self = .nominal
        case .fair: self = .fair
        case .serious: self = .serious
        case .critical: self = .critical
        // A state Apple adds later would sit beyond critical; treating it as nominal would hide the heat.
        @unknown default: self = .critical
        }
    }

    static var current: ThermalLevel {
        ThermalLevel(ProcessInfo.processInfo.thermalState)
    }

    static func < (lhs: ThermalLevel, rhs: ThermalLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

/// Reports thermal state changes from `ProcessInfo.thermalStateDidChangeNotification`: the system posts it
/// when the state moves, so there is no polling. Listens only between `start()` and `stop()`.
final class SystemStatsThermalObserver {
    /// Called with the level before and after each change.
    var levelDidChange: ((_ previous: ThermalLevel, _ current: ThermalLevel) -> Void)?

    private var token: NSObjectProtocol?
    private var level = ThermalLevel.nominal

    var isRunning: Bool { token != nil }

    func start() {
        guard token == nil else { return }
        // Whatever the Mac already is at this point is the baseline, not a change.
        level = .current
        token = NotificationCenter.default.addObserver(
            forName: ProcessInfo.thermalStateDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.publishChange() }
        }
    }

    func stop() {
        if let token {
            NotificationCenter.default.removeObserver(token)
        }
        token = nil
    }

    private func publishChange() {
        let previous = level
        level = .current
        guard level != previous else { return }
        levelDidChange?(previous, level)
    }
}
