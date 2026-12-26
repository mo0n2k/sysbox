import AppKit
import SwiftUI
import Testing
@testable import sysbox

@Suite struct PanelSetupTests {
    private func setup(_ on: String, off: String = "") -> PanelSetup {
        PanelSetup(modules: (on + off).map {
            PanelSetup.Module(
                id: String($0), isOn: on.contains($0), shown: ["number", "bar", "graph"], defaults: ["number", "bar", "graph"]
            )
        })
    }
    private func order(_ setup: PanelSetup) -> String { setup.on.map(\.id).joined() }

    @Test func modulesMoveBeforeAPosition() {
        for (id, index, expected) in [("a", 0, "abcd"), ("a", 1, "abcd"), ("a", 2, "bacd"), ("a", 4, "bcda"), ("d", 0, "dabc"), ("c", 1, "acbd")] {
            var new = setup("abcd")
            new.placeModule(id, at: index)
            #expect(order(new) == expected, "\(id) to \(index)")
        }
    }

    @Test func addingAModuleKeepsTheOthers() {
        var new = setup("ab", off: "xy")
        new.placeModule("y", at: 1)
        #expect(order(new) == "ayb")
        new.placeModule("x", at: 3)
        #expect(order(new) == "aybx")
        new.placeModule("nope", at: 0)
        #expect(order(new) == "aybx")
        #expect(new.modules.count == 4)

        var empty = setup("", off: "xy")
        empty.placeModule("y", at: 0)
        #expect(order(empty) == "y")
    }

    @Test func elementsMoveAndReturnToTheirUsualPlace() {
        var new = setup("a")
        new.placeElement("graph", in: "a", at: 0)
        #expect(new["a"]?.shown == ["graph", "number", "bar"])
        new.placeElement("graph", in: "a", at: 3)
        #expect(new["a"]?.shown == ["number", "bar", "graph"])
        new.removeElement("bar", from: "a")
        #expect(new["a"]?.shown == ["number", "graph"])
        new.placeElement("bar", in: "a")
        #expect(new["a"]?.shown == ["number", "bar", "graph"])
        new.placeElement("nope", in: "a")
        #expect(new["a"]?.shown.count == 3)
    }

    @Test func aPairReplacesItsRows() {
        let all = ["title", "down", "up", "pair", "ip"]
        var new = PanelSetup(modules: [PanelSetup.Module(
            id: "net", isOn: true, defaults: ["title", "down", "up", "ip"], all: all, replaces: ["pair": ["down", "up"]]
        )])
        new.placeElement("pair", in: "net")
        #expect(new["net"]?.shown == ["title", "pair", "ip"])
        // The rows can come back next to it, and moving the pair leaves them alone.
        new.placeElement("up", in: "net")
        #expect(new["net"]?.shown == ["title", "up", "pair", "ip"])
        new.placeElement("pair", in: "net", at: 0)
        #expect(new["net"]?.shown == ["pair", "title", "up", "ip"])
        new.removeElement("pair", from: "net")
        new.placeElement("down", in: "net")
        new.placeElement("pair", in: "net", at: 4)
        #expect(new["net"]?.shown == ["title", "ip", "pair"])
    }

    @Test func removingTheLastElementTurnsTheModuleOff() {
        var new = setup("ab")
        for element in ["number", "bar", "graph"] { new.removeElement(element, from: "a") }
        #expect(order(new) == "b")
        #expect(new["a"]?.shown == ["number", "bar", "graph"])
        new.placeElement("graph", in: "a")
        #expect(order(new) == "ab")
        #expect(new["a"]?.shown == ["graph"])
    }
}

@MainActor
@Suite struct LayoutSettingsTests {
    private let modules = ModuleRegistry.makeAll()

    /// The saved files of phases 1 to 3, as they were written.
    @Test(arguments: [
        ["panel.topLeft": [334.0, 691.0]],
        ["panel.topLeft": [334.0, 691.0], "panel.locked": true, "module.cpu.enabled": false],
        [
            "module.gpu.enabled": true, "module.power.enabled": true, "panel.floatOnTop": false,
            "panel.snapSpot": "topLeft", "panel.snapToEdges": true, "panel.topLeft": [24.0, 1049.0], "refresh.seconds": 5,
        ],
    ] as [[String: any Sendable]])
    func olderSettingsAreKept(values: [String: any Sendable]) {
        let store = MemoryStore(values)
        let settings = Settings(store: store)
        let setup = settings.setup(for: modules)
        #expect(setup.modules.map(\.id) == modules.map(\.id))
        #expect(setup.modules.allSatisfy { $0.shown == $0.defaults })
        #expect(setup["cpu"]?.isOn == (values["module.cpu.enabled"] as? Bool ?? true))
        #expect(setup["power"]?.isOn == (values["module.power.enabled"] as? Bool ?? false))
        #expect(setup.refreshSeconds == (values["refresh.seconds"] as? Int ?? 2))
        #expect(setup.display == DisplayOptions())
        // Reading writes nothing.
        #expect(NSDictionary(dictionary: store.values) == NSDictionary(dictionary: values))
    }

    @Test func layoutSurvivesARealPropertyList() throws {
        let store = MemoryStore()
        let settings = Settings(store: store)
        var setup = settings.setup(for: modules)
        setup.placeModule("network", at: 0)
        setup.placeElement("graph", in: "cpu", at: 0)
        setup.removeElement("bar", from: "ram")
        setup.display = DisplayOptions(temperature: .fahrenheit, speed: .bits, graphReadings: 120)
        settings.saveLayout(setup)
        settings.display = setup.display
        let data = try PropertyListSerialization.data(fromPropertyList: store.values, format: .binary, options: 0)
        let loaded = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        #expect(Settings(store: MemoryStore(try #require(loaded))).setup(for: modules) == setup)
    }

    @Test func damagedLayoutsFallBack() {
        let bad: [Any] = [
            "text", 5, ["order": 3, "shown": "x"], ["order": [1, "cpu", "cpu", "nope"], "shown": ["cpu": [7, "nope"]]],
        ]
        for value in bad {
            let settings = Settings(store: MemoryStore([
                "panel.layout.v1": value, "units.temperature": 9, "units.speed": "furlongs", "graph.readings": 1_000_000,
            ]))
            let setup = settings.setup(for: modules)
            #expect(setup.modules.map(\.id) == modules.map(\.id))
            #expect(setup.modules.allSatisfy { $0.shown == $0.defaults })
            #expect(setup.display == DisplayOptions())
        }
    }

    @Test func newPartsAppearInTheirUsualPlaceAndRemovedOnesStayAway() {
        // As if "bar" and most modules were added after this was saved.
        let settings = Settings(store: MemoryStore(["panel.layout.v1": [
            "order": ["ram", "cpu"], "shown": ["ram": ["graph", "number"]],
            "hidden": ["ram": ["used", "total", "pressure", "swap"]],
        ] as [String: Any]]))
        let setup = settings.setup(for: modules)
        #expect(setup["ram"]?.shown == ["graph", "number", "bar"])
        #expect(Array(setup.modules.map(\.id).prefix(3)) == ["ram", "cpu", "gpu"])
    }
}

@Suite struct PairTests {
    @Test func shortNumbersFitTheirSlots() {
        #expect(Format.shortSpeed(41_000) == "41.0 KB/s")
        #expect(Format.shortSpeed(2_142_000) == "2.14 MB/s")
        #expect(Format.shortSpeed(2_142_000, unit: .bits) == "17.1 Mb/s")
        #expect(Format.shortSpeed(nil) == "n/a")
        #expect(Format.shortBytes(40_500_000_000) == "40.5 GB")
        for power in stride(from: 0.0, to: 13, by: 0.01) {
            let value = pow(10, power)
            #expect(Format.shortBytes(value).count <= 7)
            if power < 11.9 { #expect(Format.shortSpeed(value).count <= 9 && Format.shortSpeed(value / 8, unit: .bits).count <= 9) }
        }
    }

    @MainActor
    @Test func pairsStartHiddenAndNameRealElements() {
        for module in ModuleRegistry.makeAll() {
            let entry = PanelSetup.Module(module, isOn: true)
            for (pair, rows) in entry.replaces {
                #expect(!entry.shown.contains(pair))
                #expect(rows.allSatisfy(entry.all.contains))
            }
        }
    }
}

@Suite struct DropSlotTests {
    // Two columns: three parts, then one.
    private let frames = [
        CGRect(x: 0, y: 0, width: 100, height: 20), CGRect(x: 0, y: 30, width: 100, height: 20),
        CGRect(x: 0, y: 60, width: 100, height: 20), CGRect(x: 130, y: 0, width: 100, height: 20),
    ]

    @Test func landsBetweenTheNearestParts() {
        func index(_ x: CGFloat, _ y: CGFloat) -> Int? { DropSlot.nearest(to: CGPoint(x: x, y: y), in: frames)?.index }
        #expect(index(50, -10) == 0)
        #expect(index(50, 9) == 0)
        #expect(index(50, 11) == 1)
        #expect(index(-20, 45) == 2)
        #expect(index(50, 500) == 3)
        #expect(index(125, 5) == 3)
        #expect(index(200, 100) == 4)
        #expect(DropSlot.nearest(to: .zero, in: []) == nil)
        #expect(DropSlot.nearest(to: CGPoint(x: 50, y: 25), in: frames)?.line == CGRect(x: 0, y: 24, width: 100, height: 2))
    }
}

@Test func unitsAndGraphLengths() {
    #expect(Format.temperature(100, unit: .fahrenheit) == "212°F")
    #expect(DisplayOptions.graphLength(readings: 30, refreshSeconds: 1) == "30 seconds")
    #expect(DisplayOptions.graphLength(readings: 60, refreshSeconds: 1) == "1 minute")
    #expect(DisplayOptions.graphLength(readings: 60, refreshSeconds: 2) == "2 minutes")
    #expect(DisplayOptions.graphLength(readings: 30, refreshSeconds: 5) == "2.5 minutes")
}

@MainActor
@Suite(.serialized) struct CustomizerTests {
    let store = MemoryStore()
    let monitor: Monitor
    let panel: DesktopPanel
    let customizer: Customizer

    init() {
        let settings = Settings(store: store)
        monitor = Monitor(modules: ModuleRegistry.makeAll(), settings: settings)
        panel = DesktopPanel(monitor: monitor, settings: settings)
        panel.window.alphaValue = 0
        customizer = Customizer(monitor: monitor, settings: settings, panel: panel)
    }

    private var shown: [String] { panel.columns.flatMap { $0 }.map(\.id) }

    @Test func lookSettingsFitTheirColumn() {
        for named in NamedTheme.builtIn {
            customizer.change {
                $0.theme = named.theme
                $0.theme.hasGap = true
                $0.theme.outlineColor = named.theme.textColor
                $0.theme.barColor = named.theme.textColor
            }
            let view = NSHostingController(rootView: LookChoices(customizer: customizer).choices)
            let width = view.sizeThatFits(in: CGSize(width: 300, height: 5000)).width
            #expect(width <= 300, "\(named.name) needs \(width)")
        }
    }

    @Test func changesReachThePanelAndCanBeUndone() {
        defer { panel.window.orderOut(nil) }
        let start = customizer.setup
        let bar = PanelPart(module: "cpu", element: "bar")
        let height = panel.window.frame.height
        customizer.setShown(bar, false)
        #expect(!customizer.isShown(bar))
        #expect(panel.window.frame.height < height)
        customizer.setShown(PanelPart(module: "power"), true)
        #expect(shown.contains("power"))
        #expect(monitor.enabledIDs.contains("power"))
        customizer.change { $0.refreshSeconds = 5 }
        #expect(monitor.interval == 5)

        let end = customizer.setup
        while customizer.canUndo { customizer.undo() }
        #expect(customizer.setup == start)
        #expect(monitor.interval == 2)
        #expect(!monitor.enabledIDs.contains("power"))
        #expect(panel.window.frame.height == height)
        while customizer.canRedo { customizer.redo() }
        #expect(customizer.setup == end)
        #expect(Settings(store: store).setup(for: monitor.modules) == end)

        customizer.reset()
        #expect(customizer.setup == start)
        customizer.undo()
        #expect(customizer.setup == end)
    }

    @Test func keyboardSelectsAndMoves() {
        defer { panel.window.orderOut(nil) }
        customizer.select(step: 1)
        #expect(customizer.selection == PanelPart(module: "cpu"))
        customizer.select(step: 1)
        let number = PanelPart(module: "cpu", element: "number")
        #expect(customizer.selection == number)
        #expect(!customizer.canMove(number, by: -1))
        customizer.move(number, by: 1)
        #expect(customizer.setup["cpu"]?.shown.prefix(2) == ["bar", "number"])
        customizer.move(PanelPart(module: "cpu"), by: 1)
        #expect(shown.prefix(2) == ["gpu", "cpu"])
        customizer.removeSelection()
        #expect(!shown.contains("cpu"))
        #expect(customizer.selection == nil)
    }

    /// Real mouse events in the real window, which is invisible and lets clicks through.
    @Test func draggingInTheWindow() async throws {
        let window = CustomizeWindow(customizer: customizer)
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        window.orderBack(nil)
        defer {
            window.close()
            panel.window.orderOut(nil)
        }
        monitor.modules.lazy.compactMap { $0 as? NetworkModule }.first?.hidesAddress = true
        func settle() async throws { try await Task.sleep(for: .milliseconds(150)) }
        func drag(from start: CGPoint, to end: CGPoint, beforeDrop: () throws -> Void = {}) async throws {
            let height = try #require(window.contentView).bounds.height
            // Straight to the view under the pointer, because an inactive window drops first clicks.
            let content = try #require(window.contentView)
            let target = try #require(content.hitTest(CGPoint(x: start.x, y: height - start.y)))
            func send(_ type: NSEvent.EventType, _ point: CGPoint) throws {
                let event = try #require(NSEvent.mouseEvent(
                    with: type, location: CGPoint(x: point.x, y: height - point.y), modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 0, clickCount: 1, pressure: 1
                ))
                switch type {
                case .leftMouseDown: target.mouseDown(with: event)
                case .leftMouseUp: target.mouseUp(with: event)
                default: target.mouseDragged(with: event)
                }
            }
            try send(.leftMouseDown, start)
            for step in 1...5 {
                let part = CGFloat(step) / 5
                try send(.leftMouseDragged, CGPoint(x: start.x + (end.x - start.x) * part, y: start.y + (end.y - start.y) * part))
                try await Task.sleep(for: .milliseconds(20))
            }
            try beforeDrop()
            try send(.leftMouseUp, end)
            try await settle()
        }
        func center(_ part: PanelPart) throws -> CGPoint {
            let frame = try #require(customizer.frames[part])
            return CGPoint(x: frame.midX, y: frame.midY)
        }
        try await settle()
        monitor.refresh()
        try await settle()
        monitor.refresh()

        // Move an element: the CPU graph above its number.
        let graph = PanelPart(module: "cpu", element: "graph")
        let number = try #require(customizer.frames[PanelPart(module: "cpu", element: "number")])
        try await drag(from: center(graph), to: CGPoint(x: number.midX, y: number.minY - 4)) {
            #expect(customizer.drag?.slot?.index == 0)
            try snapshot(window, "SYSBOX_SNAPSHOT_CUSTOMIZE")
        }
        #expect(customizer.setup["cpu"]?.shown.first == "graph")

        // Drag an element out to remove it.
        let load = PanelPart(module: "cpu", element: "load")
        try await drag(from: center(load), to: CGPoint(x: window.frame.width - 10, y: 100)) {
            #expect(customizer.drag?.slot == nil)
        }
        #expect(!customizer.isShown(load))

        // Move a whole module by its handle: RAM to the top.
        let ram = try #require(customizer.frames[PanelPart(module: "ram")])
        let first = try #require(customizer.frames[PanelPart(module: "cpu")])
        try await drag(from: CGPoint(x: ram.minX - 7, y: ram.midY), to: CGPoint(x: first.midX, y: first.minY - 4))
        #expect(shown.first == "ram")
        #expect(customizer.selection == PanelPart(module: "ram"))

        // Chips: a click adds, and so does a drag onto the panel, where it was dropped.
        let views = try #require(window.contentView).descendants(DragSurfaceView.self)
        func chip(_ part: PanelPart) async throws -> CGPoint {
            let view = try #require(views.first { !$0.surface.isPanel && $0.surface.part(.zero) == part })
            view.scrollToVisible(view.bounds)
            try await settle()
            let visible = try #require(view.enclosingScrollView)
            #expect(visible.bounds.intersects(view.convert(view.bounds, to: visible)))
            let frame = view.convert(view.bounds, to: window.contentView)
            return CGPoint(x: frame.midX, y: frame.midY)
        }
        let loadChip = try await chip(load)
        try await drag(from: loadChip, to: loadChip)
        #expect(customizer.isShown(load))
        let storage = PanelPart(module: "storage", element: "free")
        let top = try #require(customizer.frames[PanelPart(module: "ram")])
        try await drag(from: chip(storage), to: CGPoint(x: top.midX, y: top.minY))
        #expect(shown.first == "storage")
        #expect(customizer.setup["storage"]?.shown == ["free"])
        // Dropped outside the panel, a chip changes nothing.
        let before = customizer.setup
        try await drag(from: chip(PanelPart(module: "power")), to: CGPoint(x: window.frame.width - 10, y: 100))
        #expect(customizer.setup == before)
    }

    /// SYSBOX_SNAPSHOT_PAIRS saves the panel with every pair.
    @Test func pairsKeepThePanelSize() async throws {
        defer { panel.window.orderOut(nil) }
        customizer.change { setup in
            for module in setup.modules {
                setup.setModule(module.id, on: !module.replaces.isEmpty)
                for pair in module.replaces.keys.sorted() { setup.placeElement(pair, in: module.id) }
            }
        }
        monitor.modules.lazy.compactMap { $0 as? NetworkModule }.first?.hidesAddress = true
        let size = panel.window.frame.size
        for _ in 0..<2 {
            monitor.refresh()
            try await Task.sleep(for: .milliseconds(300))
        }
        panel.update()
        #expect(panel.window.frame.size == size)
        try snapshot(panel.window, "SYSBOX_SNAPSHOT_PAIRS")
    }

    @Test func separatePanelsKeepTheirPlacesAndNeverOverlap() throws {
        defer {
            customizer.change { $0.arrangement.isSeparate = false }
            panel.window.orderOut(nil)
        }
        let settings = Settings(store: store)
        settings.snapsToEdges = true
        for index in monitor.modules.indices { customizer.setShown(PanelPart(module: monitor.modules[index].id), true) }
        customizer.change { $0.arrangement.isSeparate = true }
        #expect(!panel.window.isVisible)
        #expect(panel.windows.count == monitor.modules.count)
        #expect(panel.windows.allSatisfy { $0.modules.count == 1 && $0.window.alphaValue == 0 })
        func overlaps() -> Bool {
            let frames = panel.windows.map(\.window.frame)
            return frames.indices.contains { a in frames.indices.contains { $0 > a && frames[$0].insetBy(dx: 1, dy: 1).intersects(frames[a]) } }
        }
        #expect(!overlaps())
        let places = monitor.modules.map { settings.topLeft(of: $0.id) }
        #expect(!places.contains(nil))

        customizer.undo()
        #expect(panel.window.isVisible)
        #expect(panel.windows.count == 1)
        customizer.redo()
        #expect(monitor.modules.map { settings.topLeft(of: $0.id) } == places)

        customizer.setShown(PanelPart(module: "gpu"), false)
        #expect(panel.windows.count == monitor.modules.count - 1)
        #expect(settings.setup(for: monitor.modules) == customizer.setup)
    }

    @Test func partsLandInTheRightPlaceBelowANameInTheBorder() throws {
        defer {
            customizer.change { $0.arrangement.isSeparate = false }
            panel.window.orderOut(nil)
        }
        customizer.change {
            $0.theme = NamedTheme.builtIn[6].theme
            $0.arrangement.isSeparate = true
        }
        #expect(customizer.setup.namesAreInBorder)
        let shown = try #require(customizer.setup["network"]?.shown)
        #expect(shown.first == "title")
        customizer.panelFrame = CGRect(x: 0, y: 0, width: 200, height: 400)
        customizer.frames = [PanelPart(module: "network"): CGRect(x: 0, y: 0, width: 200, height: 400)]
        // Where the name was before it moved to the border.
        customizer.frames[PanelPart(module: "network", element: "title")] = CGRect(x: 0, y: 0, width: 200, height: 14)
        for (index, element) in shown.dropFirst().enumerated() {
            customizer.frames[PanelPart(module: "network", element: element)] = CGRect(x: 0, y: index * 20, width: 200, height: 14)
        }
        #expect(customizer.part(at: CGPoint(x: 50, y: 2))?.element == shown[1])
        let last = PanelPart(module: "network", element: shown[shown.count - 1])
        customizer.dragged(last, to: CGPoint(x: 50, y: 21), fromPanel: true)
        customizer.dropped()
        var expected = shown
        expected.insert(expected.removeLast(), at: 2)
        #expect(customizer.setup["network"]?.shown == expected)
    }

    @Test func readyMadeLayoutsUseRealElementsAndKeepTheModules() {
        defer { panel.window.orderOut(nil) }
        for (module, elements) in LayoutPreset.compact {
            let known = monitor.modules.first { $0.id == module }?.elements.map(\.id) ?? []
            #expect(Set(elements).isSubset(of: known), "\(module)")
        }
        let start = customizer.setup
        for preset in LayoutPreset.all {
            customizer.change(preset.apply)
            #expect(customizer.setup.modules.map(\.id) == start.modules.map(\.id))
            #expect(customizer.setup.modules.map(\.isOn) == start.modules.map(\.isOn))
            #expect(customizer.setup.modules.allSatisfy { !$0.shown.isEmpty })
            #expect(panel.window.frame.size == customizer.panelSize, "\(preset.id)")
        }
        #expect(panel.columns.count > 2)
    }

    @Test func themesApplySaveAndUndo() throws {
        defer { panel.window.orderOut(nil) }
        let start = customizer.setup
        for size in stride(from: 11.0, through: 16, by: 0.5) { customizer.change(joining: "size") { $0.theme.textSize = size } }
        #expect(panel.window.frame.width > 300)
        customizer.undo()
        #expect(customizer.setup == start)
        #expect(!customizer.canUndo)

        customizer.change { $0.theme = NamedTheme.builtIn[1].theme }
        customizer.themeName = "sysbox"
        customizer.saveTheme()
        #expect(customizer.savedThemes.isEmpty)
        customizer.themeName = " mine "
        customizer.saveTheme()
        let settings = Settings(store: store)
        #expect(settings.savedThemes == [NamedTheme(name: "mine", theme: NamedTheme.builtIn[1].theme, animation: false)])
        #expect(settings.setup(for: monitor.modules) == customizer.setup)

        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "theme.json")
        try Data("nonsense".utf8).write(to: file)
        let before = customizer.setup
        customizer.importTheme(from: file)
        #expect(customizer.setup == before)
        #expect(customizer.savedThemes.count == 1)
        try ThemeFile.data(for: NamedTheme(name: "mine", theme: NamedTheme.builtIn[2].theme)).write(to: file)
        customizer.importTheme(from: file)
        #expect(customizer.savedThemes.map(\.name) == ["mine", "mine 2"])
        #expect(customizer.setup.theme == NamedTheme.builtIn[2].theme)
        customizer.deleteTheme("mine")
        #expect(customizer.savedThemes.map(\.name) == ["mine 2"])
    }

    @Test func clocksAreReadOnlyWhileShown() async throws {
        defer { panel.window.orderOut(nil) }
        let cpu = try #require(monitor.modules.lazy.compactMap { $0 as? CPUModule }.first)
        func readTwice() async throws {
            cpu.refresh()
            try await Task.sleep(for: .milliseconds(100))
            cpu.refresh()
        }
        let clocks = ["performanceClock", "efficiencyClock"].map { PanelPart(module: "cpu", element: $0) }
        for clock in clocks { customizer.setShown(clock, false) }
        try await readTwice()
        #expect(cpu.clocks == nil)
        #expect(cpu.usage != nil)
        customizer.setShown(clocks[0], true)
        try await readTwice()
        #expect(cpu.clocks != nil)
    }

    @Test func keysWorkInTheWindow() throws {
        let window = CustomizeWindow(customizer: customizer)
        defer {
            window.close()
            panel.window.orderOut(nil)
        }
        func key(_ text: String, _ code: UInt16, _ modifiers: NSEvent.ModifierFlags = []) throws -> NSEvent {
            try #require(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0, windowNumber: window.windowNumber,
                context: nil, characters: text, charactersIgnoringModifiers: text, isARepeat: false, keyCode: code
            ))
        }
        let start = customizer.setup
        window.keyDown(with: try key("\u{F701}", 125))
        #expect(customizer.selection == PanelPart(module: "cpu"))
        #expect(window.performKeyEquivalent(with: try key("\u{F701}", 125, .command)))
        #expect(shown.prefix(2) == ["gpu", "cpu"])
        window.keyDown(with: try key("\u{7F}", 51))
        #expect(!shown.contains("cpu"))
        for _ in 0..<2 { #expect(window.performKeyEquivalent(with: try key("z", 6, .command))) }
        #expect(customizer.setup == start)
        #expect(window.performKeyEquivalent(with: try key("Z", 6, [.command, .shift])))
        #expect(shown.prefix(2) == ["gpu", "cpu"])
    }

    @Test func closingTheWindowFreesIt() async throws {
        defer { panel.window.orderOut(nil) }
        weak var view: NSView?
        weak var leaked: CustomizeWindow?
        autoreleasepool {
            let window = CustomizeWindow(customizer: customizer)
            window.alphaValue = 0
            window.ignoresMouseEvents = true
            window.orderBack(nil)
            view = window.contentView
            leaked = window
            window.close()
        }
        for _ in 0..<20 where view != nil || leaked != nil { try await Task.sleep(for: .milliseconds(100)) }
        #expect(view == nil)
        #expect(leaked == nil)
    }

    /// SYSBOX_SNAPSHOT_LOOK saves the look tab.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["SYSBOX_SNAPSHOT_LOOK"] != nil))
    func renderLookTab() async throws {
        customizer.section = .look
        customizer.change { $0.theme = NamedTheme.builtIn[6].theme }
        monitor.modules.lazy.compactMap { $0 as? NetworkModule }.first?.hidesAddress = true
        let window = CustomizeWindow(customizer: customizer)
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        window.orderBack(nil)
        defer {
            window.close()
            panel.window.orderOut(nil)
        }
        for _ in 0..<10 {
            monitor.refresh()
            try await Task.sleep(for: .milliseconds(100))
        }
        try snapshot(window, "SYSBOX_SNAPSHOT_LOOK")
    }

    /// SYSBOX_SNAPSHOT_LAYOUT saves the layout tab with separate panels.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["SYSBOX_SNAPSHOT_LAYOUT"] != nil))
    func renderLayoutTab() async throws {
        customizer.section = .layout
        customizer.change(LayoutPreset.all[2].apply)
        customizer.change { $0.arrangement = PanelSetup.Arrangement(columns: 2, isSeparate: true) }
        monitor.modules.lazy.compactMap { $0 as? NetworkModule }.first?.hidesAddress = true
        let window = CustomizeWindow(customizer: customizer)
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        window.orderBack(nil)
        defer {
            window.close()
            customizer.change { $0.arrangement.isSeparate = false }
            panel.window.orderOut(nil)
        }
        for _ in 0..<10 {
            monitor.refresh()
            try await Task.sleep(for: .milliseconds(100))
        }
        try snapshot(window, "SYSBOX_SNAPSHOT_LAYOUT")
    }

    private func snapshot(_ window: NSWindow, _ variable: String) throws {
        guard let path = ProcessInfo.processInfo.environment[variable], let view = window.contentView else { return }
        let image = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: image)
        try #require(image.representation(using: .png, properties: [:])).write(to: URL(filePath: path))
    }
}

extension NSView {
    func descendants<View: NSView>(_ type: View.Type) -> [View] {
        subviews.flatMap { ($0 as? View).map { [$0] } ?? $0.descendants(type) }
    }
}
