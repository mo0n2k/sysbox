import AppKit
import Testing
@testable import sysbox

@Suite struct PanelPlacementTests {
    let size = CGSize(width: 250, height: 400)
    let main = CGRect(x: 0, y: 0, width: 1440, height: 900)

    @Test func defaultIsTopRight() {
        let origin = PanelPlacement.origin(savedTopLeft: nil, size: size, screens: [main])
        #expect(origin == CGPoint(x: 1440 - 250 - 24, y: 900 - 400 - 24))
    }

    @Test func savedCornerStaysPutWhenHeightChanges() {
        let saved = CGPoint(x: 100, y: 800)
        for height in [200.0, 500.0] {
            let origin = PanelPlacement.origin(
                savedTopLeft: saved, size: CGSize(width: 250, height: height), screens: [main]
            )
            #expect(origin == CGPoint(x: 100, y: 800 - height))
        }
    }

    @Test func missingScreenFallsBackToMain() {
        let saved = CGPoint(x: 2000, y: 800)
        let second = CGRect(x: 1440, y: 0, width: 1920, height: 1080)
        #expect(PanelPlacement.origin(savedTopLeft: saved, size: size, screens: [main, second]).x == 2000)
        #expect(PanelPlacement.origin(savedTopLeft: saved, size: size, screens: [main]).x == 1166)
    }
}

@Suite struct SeparatePanelTests {
    let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
    let size = CGSize(width: 250, height: 200)

    private func panels(_ places: [CGPoint?]) -> [PanelPlacement.Panel] {
        places.enumerated().map { PanelPlacement.Panel(id: "\($0)", size: size, savedTopLeft: $1) }
    }

    @Test func newPanelsFillColumnsWithoutOverlap() {
        let frames = PanelPlacement.arrange(
            panels(Array(repeating: nil, count: 10)), start: CGPoint(x: 1166, y: 876), screens: [screen], avoidsOverlap: false
        )
        #expect(frames["0"] == CGRect(x: 1166, y: 676, width: 250, height: 200))
        #expect(frames["1"]?.minX == 1166)
        #expect(frames["1"]?.maxY == 664)
        let all = Array(frames.values)
        for a in all.indices {
            #expect(screen.contains(all[a]))
            for b in all.indices where b > a { #expect(!all[a].intersects(all[b])) }
        }
    }

    @Test func savedPlacesStay() {
        let places = [CGPoint(x: 100, y: 800), CGPoint(x: 120, y: 790)]
        let free = PanelPlacement.arrange(panels(places), start: .zero, screens: [screen], avoidsOverlap: false)
        #expect(free["0"]?.origin == CGPoint(x: 100, y: 600))
        #expect(free["1"]?.origin == CGPoint(x: 120, y: 590))
        let snapped = PanelPlacement.arrange(panels(places), start: .zero, screens: [screen], avoidsOverlap: true)
        #expect(snapped["0"]?.origin == CGPoint(x: 100, y: 600))
        #expect(snapped["1"].map { !$0.intersects(snapped["0"]!) } == true)
    }

    @Test func snapsToEdgesAndToOtherPanels() {
        let other = CGRect(x: 1166, y: 676, width: 250, height: 200)
        func snap(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            PanelPlacement.snapped(CGRect(origin: CGPoint(x: x, y: y), size: size), others: [other], screen: screen).origin
        }
        #expect(snap(30, 30) == CGPoint(x: 24, y: 24))
        #expect(snap(1150, 450) == CGPoint(x: 1166, y: 464))
        #expect(snap(900, 670) == CGPoint(x: 904, y: 676))
        #expect(!CGRect(origin: snap(1166, 676), size: size).intersects(other))
    }

    /// Far too many panels still get a place on the screen.
    @Test func aFullScreenDoesNotLosePanels() {
        let frames = PanelPlacement.arrange(
            panels(Array(repeating: nil, count: 40)), start: CGPoint(x: 24, y: 876), screens: [screen], avoidsOverlap: true
        )
        #expect(frames.count == 40)
        #expect(frames.values.allSatisfy(screen.contains))
    }
}

/// Reads this Mac for real.
@MainActor
@Suite struct LiveTests {
    @Test func readersReturnPlausibleValues() throws {
        let cpu = CPUReader()
        let cores = ProcessInfo.processInfo.processorCount
        #expect(try #require(cpu.ticks()).count == cores)
        #expect(cpu.coreKinds().count == cores)
        #expect(cpu.loadAverage()?.count == 3)
        let ram = RAMReader()
        let total = try #require(ram.total())
        #expect(total == ProcessInfo.processInfo.physicalMemory)
        #expect(try #require(ram.used()) < total)
        #expect(ram.pressure() != nil)
        #expect(ram.swapUsed() != nil)
    }

    private func makePanel(_ store: MemoryStore) -> (DesktopPanel, Monitor, Settings) {
        let settings = Settings(store: store)
        let monitor = Monitor(modules: ModuleRegistry.makeAll(), settings: settings)
        let panel = DesktopPanel(monitor: monitor, settings: settings)
        // Tests must not show up on the desktop.
        panel.window.alphaValue = 0
        return (panel, monitor, settings)
    }

    @Test func newReadingsNeverChangeThePanelSize() async throws {
        let (panel, monitor, _) = makePanel(MemoryStore())
        defer { panel.window.orderOut(nil) }
        // Every module on, so this also checks that a full panel fits the screen.
        monitor.modules.forEach { monitor.setEnabled(true, for: $0) }
        monitor.modules.lazy.compactMap { $0 as? NetworkModule }.first?.hidesAddress = true
        panel.update()
        let screen = try #require(NSScreen.screens.first).visibleFrame
        #expect(screen.contains(panel.window.frame))
        let empty = panel.window.frame.size
        #expect(empty.width >= Theme.standard.columnWidth + 2 * Theme.standard.padding)
        monitor.refresh()
        try await Task.sleep(for: .milliseconds(200))
        monitor.refresh()
        panel.update()
        #expect(panel.window.frame.size == empty)
        // SYSBOX_SNAPSHOT=/path/file.png saves the panel as an image.
        if let path = ProcessInfo.processInfo.environment["SYSBOX_SNAPSHOT"] {
            for _ in 0..<58 {
                try await Task.sleep(for: .milliseconds(250))
                monitor.refresh()
            }
            try await Task.sleep(for: .milliseconds(200))
            let view = try #require(panel.window.contentView)
            let image = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
            view.cacheDisplay(in: view.bounds, to: image)
            try #require(image.representation(using: .png, properties: [:])).write(to: URL(filePath: path))
        }
    }

    @Test func levelLockAndModulesFollowSettings() {
        let (panel, monitor, settings) = makePanel(MemoryStore())
        defer { panel.window.orderOut(nil) }
        let icons = Int(CGWindowLevelForKey(.desktopIconWindow))
        #expect(panel.window.level.rawValue > icons)
        #expect(panel.window.level.rawValue < NSWindow.Level.normal.rawValue)
        #expect(!panel.window.ignoresMouseEvents)
        settings.isLocked = true
        settings.floatsOnTop = true
        panel.update()
        #expect(panel.window.ignoresMouseEvents)
        #expect(panel.window.level == .floating)

        let before = panel.window.frame
        monitor.setEnabled(false, for: monitor.modules[1])
        panel.update()
        #expect(panel.window.frame.height < before.height)
        #expect(panel.window.frame.maxY == before.maxY)
        monitor.modules.forEach { monitor.setEnabled(false, for: $0) }
        panel.update()
        #expect(!panel.window.isVisible)
    }

    @Test func draggingMovesThePanelAndSavesIt() throws {
        let (panel, _, settings) = makePanel(MemoryStore())
        defer { panel.window.orderOut(nil) }
        let view = try #require(panel.window.contentView)
        #expect(view.hitTest(CGPoint(x: 100, y: 100)) === view)
        let start = panel.window.frame.origin
        func event(_ type: NSEvent.EventType, _ x: CGFloat, _ y: CGFloat) throws -> NSEvent {
            try #require(NSEvent.mouseEvent(
                with: type, location: CGPoint(x: x, y: y), modifierFlags: [], timestamp: 0,
                windowNumber: panel.window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
            ))
        }
        view.mouseDown(with: try event(.leftMouseDown, 50, 50))
        view.mouseUp(with: try event(.leftMouseUp, 50, 50))
        #expect(settings.panelTopLeft == nil)
        view.mouseDown(with: try event(.leftMouseDown, 50, 50))
        view.mouseDragged(with: try event(.leftMouseDragged, 20, 40))
        view.mouseUp(with: try event(.leftMouseUp, 20, 40))
        #expect(panel.window.frame.origin == CGPoint(x: start.x - 30, y: start.y - 10))
        #expect(settings.panelTopLeft == CGPoint(x: panel.window.frame.minX, y: panel.window.frame.maxY))

        // The panel starts at the top right, so a small drag snaps back there.
        settings.snapsToEdges = true
        view.mouseDown(with: try event(.leftMouseDown, 50, 50))
        view.mouseDragged(with: try event(.leftMouseDragged, 40, 45))
        view.mouseUp(with: try event(.leftMouseUp, 40, 45))
        #expect(settings.snapSpot == .topRight)
        #expect(settings.panelTopLeft == CGPoint(x: start.x, y: start.y + panel.window.frame.height))
    }

    @Test func aSeparatePanelIsDraggedOnItsOwnAndSnapsNextToTheOthers() async throws {
        let (panel, monitor, settings) = makePanel(MemoryStore())
        settings.panelTopLeft = CGPoint(x: 60, y: 800)
        settings.arrangement = PanelSetup.Arrangement(isSeparate: true)
        panel.update()
        defer {
            settings.arrangement = PanelSetup.Arrangement()
            panel.update()
            panel.window.orderOut(nil)
        }
        func window(_ id: String) throws -> NSPanel { try #require(panel.windows.first { $0.modules == [id] }?.window) }
        let others = Dictionary(uniqueKeysWithValues: monitor.modules.map(\.id).filter { $0 != "gpu" }.map { ($0, settings.topLeft(of: $0)) })
        func drag(_ x: CGFloat, _ y: CGFloat) throws {
            let gpu = try window("gpu")
            let view = try #require(gpu.contentView)
            func event(_ type: NSEvent.EventType, _ x: CGFloat, _ y: CGFloat) throws -> NSEvent {
                try #require(NSEvent.mouseEvent(
                    with: type, location: CGPoint(x: x, y: y), modifierFlags: [], timestamp: 0,
                    windowNumber: gpu.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
                ))
            }
            view.mouseDown(with: try event(.leftMouseDown, 50, 50))
            view.mouseDragged(with: try event(.leftMouseDragged, 50 + x, 50 + y))
            view.mouseUp(with: try event(.leftMouseUp, 50 + x, 50 + y))
        }
        let start = try #require(settings.topLeft(of: "gpu"))
        try drag(3, 2)
        #expect(settings.topLeft(of: "gpu") == CGPoint(x: start.x + 3, y: start.y + 2))
        settings.snapsToEdges = true
        try drag(2, 1)
        let snapped = try #require(settings.topLeft(of: "gpu"))
        #expect(snapped != CGPoint(x: start.x + 5, y: start.y + 3))
        let size = try window("gpu").frame.size
        let gpu = CGRect(x: snapped.x, y: snapped.y - size.height, width: size.width, height: size.height)
        for id in others.keys where monitor.enabledIDs.contains(id) {
            #expect(settings.topLeft(of: id) == others[id])
            #expect(!(try window(id).frame.insetBy(dx: 1, dy: 1).intersects(gpu)))
        }
    }

    /// The panel glides for 0.18 s, longer when other tests keep the main thread busy.
    private func glided(_ isThere: () -> Bool) async throws {
        for _ in 0..<60 where !isThere() { try await Task.sleep(for: .milliseconds(50)) }
    }

    /// macOS doesn't move windows step by step while the display sleeps.
    @Test(.enabled(if: CGDisplayIsAsleep(CGMainDisplayID()) == 0)) func snappingFollowsTheSettingAndTheLock() async throws {
        let off = ["gpu", "temperature", "battery", "network"].map { ("module.\($0).enabled", false) }
        let store = MemoryStore(Dictionary(uniqueKeysWithValues: off))
        let (panel, monitor, settings) = makePanel(store)
        defer { panel.window.orderOut(nil) }
        let screen = try #require(NSScreen.screens.first).visibleFrame
        func expected(_ spot: SnapSpot) -> CGPoint { spot.origin(size: panel.window.frame.size, screen: screen) }

        settings.isLocked = true
        let start = CGPoint(x: screen.minX + 60, y: screen.minY + 70 + panel.window.frame.height)
        settings.panelTopLeft = start
        panel.update()
        try await glided { CGPoint(x: panel.window.frame.minX, y: panel.window.frame.maxY) == start }
        panel.setSnapping(true)
        #expect(settings.snapSpot == nil)
        #expect(CGPoint(x: panel.window.frame.minX, y: panel.window.frame.maxY) == start)

        settings.isLocked = false
        panel.update()
        try await glided { panel.window.frame.origin == expected(.bottomLeft) }
        #expect(settings.snapSpot == .bottomLeft)
        #expect(panel.window.frame.origin == expected(.bottomLeft))

        monitor.setEnabled(false, for: monitor.modules[0])
        panel.update()
        #expect(panel.window.frame.origin == expected(.bottomLeft))

        let snapped = panel.window.frame
        panel.setSnapping(false)
        #expect(panel.window.frame == snapped)
        #expect(settings.snapSpot == nil)
    }
}
