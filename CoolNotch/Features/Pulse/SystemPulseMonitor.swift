import Foundation
import Observation
import OSLog

/// The Mac's vital signs for the Pulse widget. Sampling runs only between `startSampling(_:)` and
/// `stopSampling()`, which the widget calls as it comes on and off screen; nothing here runs while the
/// notch is closed. The two observers are event-driven and switched by `AppModel+Pulse`.
@Observable
final class SystemPulseMonitor {
    /// Rates need two readings, so the second one comes after the shortest interval instead of a full one:
    /// the nook is often open for only a few seconds.
    private static let firstRateDelay: TimeInterval = 1
    /// A quarter of the interval lets the system fold the wakeup into others nearby.
    private static let toleranceShare = 0.25

    private(set) var readings = PulseReadings()
    /// Nil on a Mac without a battery, and while the battery row is hidden.
    private(set) var battery: PowerSourceSnapshot?
    /// True when the system refused a counter read; sampling has stopped and the widget says so.
    private(set) var hasReadFailed = false

    /// Listens while the Pulse widget is enabled in the nook.
    let memoryPressure = SystemStatsMemoryPressureObserver()
    /// Listens while "Glow when the Mac runs hot" is on.
    let thermalObserver = SystemStatsThermalObserver()

    @ObservationIgnored private let reader = SystemStatsReader()
    @ObservationIgnored private let power = PowerService()
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var rows: Set<PulseRow> = []

    var isSampling: Bool { timer != nil }

    init() {
        power.snapshotDidChange = { [weak self] in self?.battery = $0 }
    }

    /// Takes the baseline reading now and then one per interval. Stop point: `stopSampling()`, called when
    /// the widget disappears (the nook closed) or the notch is no longer visible to the user, and a failed
    /// read. The reads are three syscalls measured at under 50 microseconds together, so they stay on the
    /// main actor: hopping to another executor would cost more than the work.
    func startSampling(_ plan: PulseSamplingPlan) {
        stopSampling()
        rows = plan.rows
        hasReadFailed = false
        if rows.contains(.battery) {
            // Battery changes arrive as IOKit notifications, so the battery is never sampled.
            power.start()
        }
        takeSample()
        guard !hasReadFailed else { return }
        let timer = Timer(
            fire: Date(timeIntervalSinceNow: Self.firstRateDelay), interval: plan.interval, repeats: true
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.takeSample() }
        }
        timer.tolerance = plan.interval * Self.toleranceShare
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    /// Also releases the history, so a closed nook holds no samples.
    func stopSampling() {
        timer?.invalidate()
        timer = nil
        power.stop()
        battery = nil
        readings = PulseReadings()
    }

    private func takeSample() {
        do {
            readings.consume(try readSample())
        } catch {
            Logger.services.error("Pulse stopped sampling: \(String(describing: error), privacy: .public)")
            timer?.invalidate()
            timer = nil
            hasReadFailed = true
        }
    }

    private func readSample() throws -> PulseSample {
        PulseSample(
            uptime: ProcessInfo.processInfo.systemUptime,
            cpu: try reader.cpuTicks(),
            memory: rows.contains(.memory) ? try reader.memoryPages() : nil,
            network: rows.contains(.network) ? try reader.networkByteCounters() : nil,
            thermal: .current
        )
    }
}
