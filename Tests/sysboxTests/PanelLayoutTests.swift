import AppKit
import Testing
@testable import sysbox

/// Separate panels in every theme. Sizes come from the real modules.
@MainActor
@Suite struct PanelLayoutTests {
    enum Kind: CaseIterable {
        /// Stacked from a corner, with the usual gap.
        case leftColumn, rightColumn, bottomRight
        /// Snapped to each other: two columns, or a row.
        case twoColumns, row
        /// In the corners, or anywhere.
        case corners, free
    }

    static let screen = CGRect(x: 0, y: 0, width: 1710, height: 1073)
    let modules = ModuleRegistry.makeAll()
    let usual = ["system", "cpu", "gpu", "temperature", "ram", "network"]

    private func sizes(_ theme: Theme, _ ids: [String]) -> [String: CGSize] {
        let setup = PanelSetup(modules: modules.map { PanelSetup.Module($0, isOn: ids.contains($0.id)) }, theme: theme, arrangement: .init(isSeparate: true))
        let look = PanelMetrics(theme: theme, isSeparate: true)
        return Dictionary(uniqueKeysWithValues: PanelBlock.all(in: setup, modules: modules).map {
            ($0.id, CGSize(width: look.columnWidth, height: look.height($0)))
        })
    }

    /// Where a user put the panels while these were their sizes.
    private func places(_ kind: Kind, _ sizes: [String: CGSize], _ ids: [String]) -> [String: CGRect] {
        let area = Self.screen.insetBy(dx: 24, dy: 24), gap = PanelPlacement.gap
        func stack(_ ids: ArraySlice<String>, x: CGFloat) -> [String: CGRect] {
            var y = area.maxY
            return Dictionary(uniqueKeysWithValues: ids.map { id in
                let size = sizes[id]!
                y -= size.height + gap
                return (id, CGRect(origin: CGPoint(x: x, y: y + gap), size: size))
            })
        }
        let width = sizes[ids[0]]!.width
        switch kind {
        case .leftColumn: return stack(ids[..<3], x: area.minX)
        case .rightColumn: return stack(ids[..<3], x: area.maxX - width)
        case .bottomRight:
            var y = area.minY
            return Dictionary(uniqueKeysWithValues: ids[..<3].map { id in
                defer { y += sizes[id]!.height + gap }
                return (id, CGRect(origin: CGPoint(x: area.maxX - width, y: y), size: sizes[id]!))
            })
        case .twoColumns: return stack(ids[..<3], x: area.minX).merging(stack(ids[3...], x: area.minX + width + gap)) { $1 }
        case .row:
            return Dictionary(uniqueKeysWithValues: ids[..<4].enumerated().map { index, id in
                (id, CGRect(x: area.maxX - width - CGFloat(index) * (width + gap), y: area.maxY - sizes[id]!.height, width: width, height: sizes[id]!.height))
            })
        case .corners:
            let spots = [CGPoint(x: area.minX, y: area.maxY), CGPoint(x: area.maxX - width, y: area.maxY),
                         CGPoint(x: area.minX, y: area.minY), CGPoint(x: area.maxX - width, y: area.minY)]
            return Dictionary(uniqueKeysWithValues: zip(ids, spots).map { id, spot in
                (id, CGRect(origin: CGPoint(x: spot.x, y: spot.y == area.maxY ? spot.y - sizes[id]!.height : spot.y), size: sizes[id]!))
            })
        case .free:
            let spots = [CGPoint(x: 301, y: 640), CGPoint(x: 317, y: 377), CGPoint(x: 700, y: 500), CGPoint(x: 1204, y: 90)]
            return Dictionary(uniqueKeysWithValues: zip(ids, spots).map { ($0, CGRect(origin: $1, size: sizes[$0]!)) })
        }
    }

    private func arrange(_ sizes: [String: CGSize], _ places: [String: CGRect], _ overlaps: Set<PanelLayout.Pair> = [], screen: CGRect = screen) -> [String: CGRect] {
        PanelLayout.arrange(sizes.filter { places[$0.key] != nil }, places: places, overlaps: overlaps, screens: [screen])
    }

    @Test(arguments: Kind.allCases)
    func panelsStayApartInEveryPairOfThemes(kind: Kind) {
        let all = NamedTheme.builtIn.map { ($0.name, sizes($0.theme, usual)) }
        for (from, old) in all {
            let places = places(kind, old, usual)
            #expect(PanelLayout.closePairs(places).isEmpty || kind == .free)
            // Nothing moves without a reason.
            if PanelLayout.closePairs(places).isEmpty { #expect(arrange(old, places) == places, "\(from)") }
            for (to, new) in all {
                let frames = arrange(new, places)
                #expect(PanelLayout.closePairs(frames).isEmpty, "\(kind) \(from) to \(to)")
                #expect(frames.count == places.count)
                for (id, frame) in frames {
                    #expect(frame.size == new[id])
                    #expect(Self.screen.contains(frame), "\(kind) \(from) to \(to): \(id)")
                }
                switch kind {
                case .leftColumn, .rightColumn, .bottomRight:
                    let column = (kind == .bottomRight ? usual[..<3].reversed() : Array(usual[..<3])).map { frames[$0]! }
                    // Same order, same gap, same edge.
                    #expect(zip(column, column.dropFirst()).allSatisfy { abs($0.minY - $1.maxY - PanelPlacement.gap) < 0.01 })
                    let area = Self.screen.insetBy(dx: 24, dy: 24)
                    #expect(kind == .leftColumn ? column[0].minX == area.minX : column.allSatisfy { abs($0.maxX - area.maxX) < 0.01 })
                    #expect(kind == .bottomRight ? column[2].minY == area.minY : column[0].maxY == area.maxY)
                case .row:
                    let row = usual[..<4].map { frames[$0]! }
                    #expect(zip(row, row.dropFirst()).allSatisfy { abs($0.minX - $1.maxX - PanelPlacement.gap) < 0.01 && $0.maxY == $1.maxY })
                case .twoColumns, .corners, .free: break
                }
            }
        }
    }

    /// The titles of "outline" make panels exactly one gap taller, so they touched.
    @Test func touchingIsTooClose() {
        let a = CGRect(x: 0, y: 100, width: 250, height: 100)
        #expect(PanelPlacement.isTooClose(a, CGRect(x: 0, y: 0, width: 250, height: 100)))
        #expect(PanelPlacement.isTooClose(a, CGRect(x: 255, y: 100, width: 250, height: 100)))
        #expect(!PanelPlacement.isTooClose(a, CGRect(x: 0, y: -12, width: 250, height: 100)))
        #expect(!PanelPlacement.isTooClose(a, CGRect(x: 262, y: 100, width: 250, height: 100)))
    }

    @Test func overlapsOnPurposeStayUntilASizeChanges() {
        let size = CGSize(width: 250, height: 200)
        let places = ["a": CGRect(x: 100, y: 600, width: 250, height: 200), "b": CGRect(x: 120, y: 590, width: 250, height: 200)]
        let pairs = PanelLayout.closePairs(places)
        #expect(pairs == [PanelLayout.Pair("b", "a")])
        #expect(arrange(["a": size, "b": size], places, pairs) == places)
        #expect(PanelLayout.closePairs(arrange(["a": size, "b": size], places)).isEmpty)
        #expect(PanelLayout.closePairs(arrange(["a": size, "b": CGSize(width: 250, height: 212)], places, pairs)).isEmpty)
    }

    /// Everything on, large text, small and turned screens.
    @Test func crowdedScreensNeverLosePanels() {
        let all = modules.map(\.id)
        for named in NamedTheme.builtIn {
            for size in [11.0, 14, 18] {
                var theme = named.theme
                let places = places(.twoColumns, sizes(theme, all), all)
                theme.textSize = size
                let new = sizes(theme, all)
                for screen in [Self.screen, CGRect(x: 0, y: 0, width: 1280, height: 720), CGRect(x: -900, y: 0, width: 900, height: 1440)] {
                    let frames = arrange(new, places, screen: screen)
                    #expect(frames.count == all.count)
                    let fits = new.values.allSatisfy { $0.height <= screen.height && $0.width <= screen.width }
                    if fits { #expect(frames.values.allSatisfy { screen.insetBy(dx: -0.01, dy: -0.01).contains($0) }, "\(named.name) \(size) \(screen)") }
                    // Only when there is really no room.
                    if !PanelLayout.closePairs(frames).isEmpty { #expect(PanelLayout.linedUp(frames, screen: screen) == nil) }
                    if screen == Self.screen, size == 11 { #expect(PanelLayout.closePairs(frames).isEmpty, "\(named.name)") }
                }
            }
        }
    }
}

/// The same with real windows, which are invisible here.
@MainActor
@Suite(.serialized) struct PanelSpacingTests {
    let store = MemoryStore()
    let settings: sysbox.Settings
    let monitor: Monitor

    init() {
        settings = sysbox.Settings(store: store)
        settings.arrangement.isSeparate = true
        settings.snapsToEdges = true
        monitor = Monitor(modules: ModuleRegistry.makeAll(), settings: settings)
        for module in monitor.modules { monitor.setEnabled(["cpu", "ram", "gpu", "network"].contains(module.id), for: module) }
    }

    private func start() -> DesktopPanel {
        let panel = DesktopPanel(monitor: monitor, settings: settings)
        panel.window.alphaValue = 0
        panel.panels.values.forEach { $0.window.alphaValue = 0 }
        return panel
    }

    /// Where the real windows are, once they have stopped gliding.
    private func frames(_ panel: DesktopPanel) async throws -> [String: CGRect] {
        func now() -> [String: CGRect] { Dictionary(uniqueKeysWithValues: panel.windows.map { ($0.modules.first!, $0.window.frame) }) }
        for _ in 0..<100 where CGDisplayIsAsleep(CGMainDisplayID()) == 0 && now() != panel.placed { try await Task.sleep(for: .milliseconds(20)) }
        // Nothing glides while the display sleeps.
        guard CGDisplayIsAsleep(CGMainDisplayID()) == 0 else { return panel.placed }
        #expect(now() == panel.placed)
        return now()
    }

    private func saved() -> [String: [Double]] { store.values.filter { $0.key.hasSuffix(".topLeft") || $0.key.hasSuffix("placedSize") }.mapValues { $0 as! [Double] } }

    @Test func everyThemeAndBackAlsoAfterARestart() async throws {
        var panel = start()
        defer { panel.panels.values.forEach { $0.hide() } }
        let before = try await frames(panel), places = saved()
        for theme in NamedTheme.builtIn + NamedTheme.builtIn.prefix(1) {
            Customizer(monitor: monitor, settings: settings, panel: panel).pick(theme)
            let now = try await frames(panel)
            #expect(PanelLayout.closePairs(now).isEmpty, "\(theme.name)")
            #expect(saved() == places)
            #expect(theme != NamedTheme.builtIn[0] || now == before)
            panel.panels.values.forEach { $0.hide() }
            panel = start()
            #expect(try await frames(panel) == now, "\(theme.name) after a restart")
            #expect(saved() == places)
        }
    }

    @Test func moreRowsAndLargerTextMoveTheOthers() async throws {
        let panel = start()
        defer { panel.panels.values.forEach { $0.hide() } }
        let customizer = Customizer(monitor: monitor, settings: settings, panel: panel)
        let before = try await frames(panel)
        customizer.change { $0.theme.textSize = 14 }
        #expect(PanelLayout.closePairs(try await frames(panel)).isEmpty)
        customizer.undo()
        customizer.setShown(PanelPart(module: "devices"), true)
        customizer.setShown(PanelPart(module: "storage"), true)
        customizer.setShown(PanelPart(module: "storage", element: "moreDrives"), true)
        #expect(PanelLayout.closePairs(try await frames(panel)).isEmpty)
        customizer.setShown(PanelPart(module: "storage"), false)
        customizer.setShown(PanelPart(module: "devices"), false)
        #expect(try await frames(panel) == before)
    }

    /// Two panels of 1.1.0 that touch. No sizes were saved then.
    @Test func touchingPanelsFromAnOlderVersionGetTheirGap() async throws {
        settings.theme = NamedTheme.builtIn[6].theme
        var panel = start()
        let first = try await frames(panel)
        let cpu = first["cpu"]!, ram = first["ram"]!
        panel.panels.values.forEach { $0.hide() }
        for key in store.values.keys where key.hasSuffix("placedSize") || key == "panel.overlaps" { store.values[key] = nil }
        store.values["module.ram.topLeft"] = [Double(cpu.minX), Double(cpu.minY)]
        panel = start()
        defer { panel.panels.values.forEach { $0.hide() } }
        let now = try await frames(panel)
        #expect(PanelLayout.closePairs(now).isEmpty)
        #expect(now["cpu"] == cpu)
        #expect(now["ram"]?.size == ram.size)
        #expect(settings.placedSize(of: "ram") == ram.size)
    }

    @Test func withoutSnappingAnUpdateMovesNothing() async throws {
        var panel = start()
        panel.panels.values.forEach { $0.hide() }
        for key in store.values.keys where key.hasSuffix("placedSize") || key == "panel.overlaps" { store.values[key] = nil }
        settings.snapsToEdges = false
        store.values["module.ram.topLeft"] = store.values["module.cpu.topLeft"]
        panel = start()
        defer { panel.panels.values.forEach { $0.hide() } }
        let now = try await frames(panel)
        #expect(now["ram"]?.minX == now["cpu"]?.minX && now["ram"]?.maxY == now["cpu"]?.maxY)
        settings.theme = NamedTheme.builtIn[6].theme
        panel.update()
        #expect(PanelLayout.closePairs(try await frames(panel)).isEmpty)
    }
}
