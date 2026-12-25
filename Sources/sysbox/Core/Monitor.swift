import Foundation
import Observation

/// Owns the modules and the refresh timer. Modules that are off are never read,
/// and nothing is read while the panel can't be seen.
@MainActor
@Observable
final class Monitor {
    /// Rates need two readings, so the second one comes early.
    static let firstInterval: TimeInterval = 0.5

    let modules: [any StatModule]
    private(set) var enabledIDs: Set<String>
    @ObservationIgnored private(set) var interval: TimeInterval

    @ObservationIgnored private let settings: Settings
    @ObservationIgnored private var timer: Timer?
    /// True between `start` and `stop`, even while no module needs the timer.
    @ObservationIgnored private var isActive = false
    @ObservationIgnored private var stoppedAt: ContinuousClock.Instant?

    init(modules: [any StatModule], settings: Settings) {
        self.modules = modules
        self.settings = settings
        interval = TimeInterval(settings.refreshSeconds)
        enabledIDs = Set(modules.filter(settings.isEnabled).map(\.id))
    }

    var isRunning: Bool { timer != nil }
    var enabledModules: [any StatModule] { modules.filter { enabledIDs.contains($0.id) } }

    func setEnabled(_ enabled: Bool, for module: any StatModule) {
        settings.setEnabled(enabled, for: module)
        module.reset(missed: 1)
        if enabled {
            enabledIDs.insert(module.id)
        } else {
            enabledIDs.remove(module.id)
        }
        if isActive { schedule() }
    }

    /// Also clears the graphs, because their points would no longer be evenly spaced in time.
    func setRefresh(seconds: Int) {
        settings.refreshSeconds = seconds
        interval = TimeInterval(settings.refreshSeconds)
        modules.forEach { $0.reset(missed: .max) }
        if isActive { schedule() }
    }

    func start() {
        guard !isActive else { return }
        isActive = true
        if let stoppedAt {
            // The last readings are too old to compare with.
            let missed = Self.missedReadings(in: stoppedAt.duration(to: .now), interval: interval)
            modules.forEach { $0.reset(missed: missed) }
        }
        schedule()
    }

    func stop() {
        guard isActive else { return }
        isActive = false
        stoppedAt = .now
        cancelTimer()
    }

    func refresh() {
        enabledModules.forEach { $0.refresh() }
    }

    static func missedReadings(in pause: Duration, interval: TimeInterval) -> Int {
        max(1, Int(min(pause / .seconds(interval), 1_000_000)))
    }

    private func cancelTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func schedule() {
        cancelTimer()
        guard !enabledIDs.isEmpty else { return }
        refresh()
        let timer = Timer(
            fire: Date(timeIntervalSinceNow: Self.firstInterval), interval: interval, repeats: true
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        // A generous tolerance lets macOS wake up once for several apps.
        timer.tolerance = interval * 0.2
        // .common keeps the panel live while the menu is open.
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }
}
