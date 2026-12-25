import Foundation
import Observation

/// Owns the modules and the refresh timer. Modules that are off are never read,
/// and neither are modules that can't be seen.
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
    /// Modules whose panel can be seen, whether they are on or not.
    @ObservationIgnored private var visibleIDs: Set<String> = []
    @ObservationIgnored private var hiddenSince: [String: ContinuousClock.Instant] = [:]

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
        updateTimer(reading: enabled ? [module.id] : [])
    }

    /// Also clears the graphs, because their points would no longer be evenly spaced in time.
    func setRefresh(seconds: Int) {
        settings.refreshSeconds = seconds
        interval = TimeInterval(settings.refreshSeconds)
        modules.forEach { $0.reset(missed: .max) }
        updateTimer(reading: visibleIDs)
    }

    func start() { show(Set(modules.map(\.id))) }
    func stop() { show([]) }

    /// Reads only these modules from now on.
    func show(_ ids: Set<String>) {
        guard ids != visibleIDs else { return }
        let new = ids.subtracting(visibleIDs)
        for id in visibleIDs.subtracting(ids) { hiddenSince[id] = .now }
        visibleIDs = ids
        for module in modules where new.contains(module.id) {
            guard let since = hiddenSince.removeValue(forKey: module.id) else { continue }
            // The last readings are too old to compare with.
            module.reset(missed: Self.missedReadings(in: since.duration(to: .now), interval: interval))
        }
        updateTimer(reading: new)
    }

    /// Reads every module that is on, seen or not.
    func refresh() {
        enabledModules.forEach { $0.refresh() }
    }

    private func refresh(_ ids: Set<String>) {
        for module in modules where enabledIDs.contains(module.id) && ids.contains(module.id) { module.refresh() }
    }

    static func missedReadings(in pause: Duration, interval: TimeInterval) -> Int {
        max(1, Int(min(pause / .seconds(interval), 1_000_000)))
    }

    /// Reads `ids` now and again soon, because rates need two readings.
    private func updateTimer(reading ids: Set<String>) {
        guard !enabledIDs.isDisjoint(with: visibleIDs) else {
            timer?.invalidate()
            timer = nil
            return
        }
        let ids = ids.intersection(visibleIDs).intersection(enabledIDs)
        guard timer == nil || !ids.isEmpty else { return }
        timer?.invalidate()
        refresh(ids)
        let timer = Timer(
            fire: Date(timeIntervalSinceNow: Self.firstInterval), interval: interval, repeats: true
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.refresh(self.visibleIDs)
            }
        }
        // A generous tolerance lets macOS wake up once for several apps.
        timer.tolerance = interval * 0.2
        // .common keeps the panel live while the menu is open.
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }
}
