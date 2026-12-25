import Foundation
import SwiftUI
import Testing
@testable import sysbox

final class MemoryStore: KeyValueStore {
    var values: [String: Any]
    init(_ values: [String: Any] = [:]) { self.values = values }
    func object(forKey key: String) -> Any? { values[key] }
    func set(_ value: Any?, forKey key: String) { values[key] = value }
}

@MainActor
final class FakeModule: StatModule {
    let id: String
    let title = "fake"
    let enabledByDefault: Bool
    var refreshes = 0
    var resets = 0
    var missed = 0
    init(id: String = "fake", enabledByDefault: Bool = true) {
        self.id = id
        self.enabledByDefault = enabledByDefault
    }
    func refresh() { refreshes += 1 }
    func reset(missed: Int) { resets += 1; self.missed = missed }
    var view: AnyView { AnyView(EmptyView()) }
}

@MainActor
@Suite struct SettingsTests {
    @Test func emptyStoreGivesDefaults() {
        let settings = Settings(store: MemoryStore())
        #expect(!settings.isLocked)
        #expect(!settings.floatsOnTop)
        #expect(settings.panelTopLeft == nil)
        #expect(settings.isEnabled(FakeModule(enabledByDefault: true)))
        #expect(!settings.isEnabled(FakeModule(enabledByDefault: false)))
    }

    @Test func valuesSurviveReloading() {
        let store = MemoryStore()
        let settings = Settings(store: store)
        settings.isLocked = true
        settings.floatsOnTop = true
        settings.panelTopLeft = CGPoint(x: -120.5, y: 900)
        settings.setEnabled(false, for: FakeModule())

        let reloaded = Settings(store: store)
        #expect(reloaded.isLocked)
        #expect(reloaded.floatsOnTop)
        #expect(reloaded.panelTopLeft == CGPoint(x: -120.5, y: 900))
        #expect(!reloaded.isEnabled(FakeModule()))
    }

    @Test func damagedValuesFallBackWithoutAffectingOthers() {
        let settings = Settings(store: MemoryStore([
            "panel.locked": "maybe",
            "panel.topLeft": [1.0],
            "module.fake.enabled": ["x"],
            "panel.floatOnTop": true,
        ]))
        #expect(!settings.isLocked)
        #expect(settings.panelTopLeft == nil)
        #expect(settings.isEnabled(FakeModule()))
        #expect(settings.floatsOnTop)
    }

    @Test(arguments: [0, -1, 3, 9999, "fast", 2.5] as [any Sendable])
    func impossibleRefreshRatesFallBack(value: any Sendable) {
        let settings = Settings(store: MemoryStore(["refresh.seconds": value, "panel.locked": true]))
        #expect(settings.refreshSeconds == 2)
        #expect(settings.isLocked)
    }

    @Test func unknownKeysAreKept() {
        let store = MemoryStore(["theme.fromTheFuture": "blue", "module.later.enabled": false])
        let settings = Settings(store: store)
        settings.isLocked = true
        settings.setEnabled(false, for: FakeModule())
        #expect(store.values["theme.fromTheFuture"] as? String == "blue")
        #expect(store.values["module.later.enabled"] as? Bool == false)
    }

    @Test func survivesRealPropertyListTypes() throws {
        let store = MemoryStore()
        let settings = Settings(store: store)
        settings.isLocked = true
        settings.panelTopLeft = CGPoint(x: 10, y: 20)
        let data = try PropertyListSerialization.data(fromPropertyList: store.values, format: .binary, options: 0)
        let loaded = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        let reloaded = Settings(store: MemoryStore(try #require(loaded)))
        #expect(reloaded.isLocked)
        #expect(reloaded.panelTopLeft == CGPoint(x: 10, y: 20))
    }
}

@MainActor
@Suite struct MonitorTests {
    @Test func modulesThatAreOffAreNeverRead() {
        let on = FakeModule(id: "on")
        let off = FakeModule(id: "off", enabledByDefault: false)
        let monitor = Monitor(modules: [on, off], settings: Settings(store: MemoryStore()))
        monitor.start()
        defer { monitor.stop() }
        monitor.refresh()
        #expect(on.refreshes == 2)
        #expect(off.refreshes == 0)

        monitor.setEnabled(false, for: on)
        monitor.refresh()
        #expect(on.refreshes == 2)
        #expect(!monitor.isRunning)
    }

    @Test func stoppingPausesReadingsAndLeavesAGap() {
        let module = FakeModule()
        let monitor = Monitor(modules: [module], settings: Settings(store: MemoryStore()))
        monitor.start()
        monitor.start()
        #expect(module.refreshes == 1)
        monitor.stop()
        #expect(!monitor.isRunning)
        monitor.setEnabled(true, for: module)
        #expect(module.refreshes == 1)
        monitor.start()
        defer { monitor.stop() }
        #expect(module.refreshes == 2)
        #expect(module.missed == 1)
        #expect(Monitor.missedReadings(in: .seconds(61), interval: 2) == 30)
    }

    @Test func changingTheRefreshRateAppliesAtOnce() {
        let store = MemoryStore()
        let module = FakeModule()
        let monitor = Monitor(modules: [module], settings: Settings(store: store))
        #expect(monitor.interval == 2)
        monitor.start()
        defer { monitor.stop() }
        monitor.setRefresh(seconds: 5)
        #expect(monitor.interval == 5)
        #expect(module.missed == .max)
        #expect(module.refreshes == 2)
        #expect(Monitor(modules: [], settings: Settings(store: store)).interval == 5)
    }

    @Test func turningAModuleOnStartsTheTimerAgain() {
        let module = FakeModule(enabledByDefault: false)
        let monitor = Monitor(modules: [module], settings: Settings(store: MemoryStore()))
        monitor.start()
        #expect(!monitor.isRunning)
        monitor.setEnabled(true, for: module)
        defer { monitor.stop() }
        #expect(monitor.isRunning)
        #expect(module.refreshes == 1)
    }
}
