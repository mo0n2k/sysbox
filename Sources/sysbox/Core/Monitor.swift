import Foundation
import Observation

/// Owns the modules and the refresh timer. Modules that are off are never read.
@MainActor
@Observable
final class Monitor {
    static let interval: TimeInterval = 2
    /// Rates need two readings, so the second one comes early.
    static let firstInterval: TimeInterval = 0.5

    let modules: [any StatModule]
    private(set) var enabledIDs: Set<String>

    @ObservationIgnored private let settings: Settings
    @ObservationIgnored private var timer: Timer?
    /// True between `start` and `stop`, even while no module needs the timer.
    @ObservationIgnored private var isActive = false

    init(modules: [any StatModule], settings: Settings) {
        self.modules = modules
        self.settings = settings
        enabledIDs = Set(modules.filter(settings.isEnabled).map(\.id))
    }

    var isRunning: Bool { timer != nil }
    var enabledModules: [any StatModule] { modules.filter { enabledIDs.contains($0.id) } }

    func setEnabled(_ enabled: Bool, for module: any StatModule) {
        settings.setEnabled(enabled, for: module)
        module.reset()
        if enabled {
            enabledIDs.insert(module.id)
        } else {
            enabledIDs.remove(module.id)
        }
        if isActive { start() }
    }

    func start() {
        stop()
        isActive = true
        guard !enabledIDs.isEmpty else { return }
        refresh()
        schedule(after: Self.firstInterval, every: Self.interval)
    }

    func stop() {
        isActive = false
        timer?.invalidate()
        timer = nil
    }

    /// Used after the display sleeps, when the last reading is too old to compare with.
    func restart() {
        enabledModules.forEach { $0.reset() }
        start()
    }

    func refresh() {
        enabledModules.forEach { $0.refresh() }
    }

    private func schedule(after delay: TimeInterval, every interval: TimeInterval) {
        let timer = Timer(fire: Date(timeIntervalSinceNow: delay), interval: interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        timer.tolerance = interval * 0.05
        // .common keeps the panel live while the menu is open.
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }
}
