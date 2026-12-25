import AppKit
import SwiftUI
import Testing
@testable import sysbox

/// The pictures for the README: the real views, filled with sample data.
/// SYSBOX_SCREENSHOTS=$PWD/docs scripts/test.sh --filter Screenshots
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["SYSBOX_SCREENSHOTS"] != nil))
struct Screenshots {
    let modules = ModuleRegistry.makeAll()

    init() { modules.forEach(Sample.fill) }

    private func setup(_ on: [String], preset: String = "everything", theme: String = "sysbox", edit: (inout PanelSetup) -> Void = { _ in }) -> PanelSetup {
        var setup = PanelSetup(modules: modules.map { PanelSetup.Module($0, isOn: on.contains($0.id)) })
        LayoutPreset.all.first { $0.id == preset }?.apply(&setup)
        setup.theme = NamedTheme.builtIn.first { $0.name == theme }?.theme ?? Theme()
        for index in setup.modules.indices { setup.modules[index].shown.removeAll { $0 == "address" } }
        edit(&setup)
        return setup
    }

    private func panel(_ setup: PanelSetup, columns: Int = 1) -> some View {
        let blocks = PanelBlock.all(in: setup, modules: modules)
        let metrics = PanelMetrics(theme: setup.theme, isSeparate: setup.arrangement.isSeparate)
        let split = ColumnLayout.split(
            heights: blocks.map(metrics.height), spacing: metrics.blockSpacing, limit: 5000, atLeast: columns, atMost: columns
        )
        return PanelView(
            columns: split.map { $0.map { blocks[$0] } }, theme: setup.theme, isSeparate: setup.arrangement.isSeparate
        )
    }

    @Test func hero() async throws {
        try await save("hero", ZStack {
            Wallpaper()
            HStack(alignment: .center, spacing: 44) {
                panel(setup(["cpu", "ram", "network"], theme: "outline"))
                panel(setup(["cpu", "gpu", "ram", "temperature", "battery", "network"], edit: { setup in
                    for index in setup.modules.indices { setup.modules[index].shown.removeAll { $0.hasSuffix("Clock") || $0 == "swap" } }
                }), columns: 2)
                panel(setup(["cpu", "storage", "devices"], theme: "pixel") { setup in
                    setup.modules[setup.modules.firstIndex { $0.id == "storage" }!].shown = ["number", "bar", "drives"]
                    setup.modules[0].shown.removeAll { $0.hasSuffix("Clock") }
                    setup.modules.append(setup.modules.remove(at: setup.modules.firstIndex { $0.id == "devices" }!))
                })
            }
        }.frame(width: 1280, height: 700))
    }

    @Test func themes() async throws {
        // Frosted glass is drawn by macOS on the real desktop, so "glass" isn't here.
        try await save("themes", ZStack {
            Wallpaper()
            Grid(horizontalSpacing: 34, verticalSpacing: 34) {
                ForEach([
                    ["sysbox", "receipt", "gauge", "neon"], ["pixel", "outline", "blueprint", "paper"], ["terminal", "ember", "bare", "sharp"],
                ], id: \.self) { row in
                    GridRow {
                        ForEach(row, id: \.self) { name in
                            panel(setup(["cpu", "ram"], theme: name == "sharp" ? "outline" : name) { setup in
                                setup.modules[0].shown = ["number", "bar", "graph", "cores", "load"]
                                setup.modules[2].shown = ["number", "bar", "used", "total"]
                                if name == "sharp" {
                                    (setup.theme.background, setup.theme.opacity) = (.seeThrough, 0.7)
                                    (setup.theme.cornerRadius, setup.theme.gapPlace, setup.theme.isDashed) = (0, .center, true)
                                    setup.theme.accentColor = ThemeColor(red: 1, green: 0.72, blue: 0.82)
                                }
                            })
                        }
                    }
                }
            }
        }.frame(width: 1320, height: 1120))
    }

    @Test func layouts() async throws {
        try await save("layouts", ZStack {
            Wallpaper()
            VStack(spacing: 40) {
                panel(setup(["cpu", "ram", "battery", "network"], preset: "wide"), columns: 4)
                HStack(alignment: .center, spacing: 40) {
                    panel(setup(["cpu", "gpu", "ram", "temperature", "network", "power"], preset: "graphs", theme: "outline") {
                        $0.arrangement.isSeparate = true
                    }, columns: 3)
                    panel(setup(["cpu", "gpu", "ram", "temperature", "battery", "network"], preset: "compact", theme: "ember"))
                }
            }
        }.frame(width: 1280, height: 600))
    }

    @Test func customizeWindow() async throws {
        let settings = Settings(store: MemoryStore())
        let monitor = Monitor(modules: modules, settings: settings)
        let desktop = DesktopPanel(monitor: monitor, settings: settings)
        desktop.window.alphaValue = 0
        let customizer = Customizer(monitor: monitor, settings: settings, panel: desktop)
        customizer.section = .look
        customizer.change {
            $0.theme = NamedTheme.builtIn[6].theme
            for index in $0.modules.indices { $0.modules[index].shown.removeAll { $0 == "address" } }
        }
        modules.forEach(Sample.fill)
        let window = CustomizeWindow(customizer: customizer)
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        window.orderBack(nil)
        defer {
            window.close()
            desktop.window.orderOut(nil)
        }
        try await Task.sleep(for: .milliseconds(500))
        try write("customize", try #require(window.contentView))
    }

    private func save(_ name: String, _ content: some View) async throws {
        let view = NSHostingView(rootView: content)
        view.frame = CGRect(origin: .zero, size: view.fittingSize)
        let window = NSWindow(contentRect: view.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = view
        view.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(300))
        try write(name, view)
    }

    private func write(_ name: String, _ view: NSView) throws {
        let image = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: image)
        let folder = try #require(ProcessInfo.processInfo.environment["SYSBOX_SCREENSHOTS"])
        try #require(image.representation(using: .jpeg, properties: [.compressionFactor: 0.88]))
            .write(to: URL(filePath: folder).appending(path: name + ".jpg"))
    }
}

/// A made-up wallpaper.
private struct Wallpaper: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.13, green: 0.17, blue: 0.3), Color(red: 0.3, green: 0.22, blue: 0.38)], startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [Color(red: 0.24, green: 0.5, blue: 0.66).opacity(0.75), .clear], center: UnitPoint(x: 0.15, y: 0.95), startRadius: 0, endRadius: 620)
            RadialGradient(colors: [Color(red: 0.86, green: 0.5, blue: 0.5).opacity(0.6), .clear], center: UnitPoint(x: 0.9, y: 0.05), startRadius: 0, endRadius: 560)
        }
    }
}

/// Made-up readings of a MacBook Air.
@MainActor
enum Sample {
    static func fill(_ module: any StatModule) {
        switch module {
        case let cpu as CPUModule:
            let cores = [0.12, 0.31, 0.08, 0.22, 0.46, 0.38, 0.29, 0.17, 0.24, 0.13]
            cpu.usage = CPUUsage(
                from: cores.map { _ in CoreTicks(user: 0, system: 0, idle: 0, nice: 0) },
                to: cores.map { CoreTicks(user: UInt32($0 * 1000), system: 0, idle: 1000 - UInt32($0 * 1000), nice: 0) }
            )
            let kinds = Dictionary(uniqueKeysWithValues: cores.indices.map { ($0, $0 < 4 ? CoreKind.performance : .efficiency) })
            cpu.groups = CoreGroup.make(cores: cores, kinds: kinds)
            cpu.load = [2.41, 2.18, 1.96]
            cpu.clocks = .init(performance: 2870, efficiency: 1640)
            cpu.history = history(0.24, swing: 0.13, seed: 1)
        case let gpu as GPUModule:
            gpu.reading = .init(usage: 0.18, megahertz: 610)
            gpu.history = history(0.18, swing: 0.1, seed: 5)
        case let ram as RAMModule:
            (ram.used, ram.total, ram.swap) = (UInt64(10.4 * 1_073_741_824), 16 * 1_073_741_824, 268_435_456)
            ram.pressure = .normal
            ram.history = history(0.65, swing: 0.03, seed: 2)
        case let temperature as TemperatureModule:
            temperature.reading = .init(cpu: 47, gpu: 43, battery: 31)
        case let battery as BatteryModule:
            var reading = BatteryReading()
            (reading.fraction, reading.state, reading.minutesLeft) = (0.82, .onBattery, 547)
            (reading.health, reading.cycles) = (0.98, 42)
            battery.reading = reading
        case let devices as DevicesModule:
            devices.devices = [
                .init(label: "macbook", fraction: 0.82), .init(label: "airpods", fraction: 0.95, sides: .init(left: 0.95, right: 1)),
                .init(label: "airpods case", fraction: 0.55, isCharging: true),
            ]
        case let network as NetworkModule:
            network.hidesAddress = true
            network.speed = .init(incoming: 2_140_000, outgoing: 41_000)
            network.total = .init(incoming: 18_400_000_000, outgoing: 1_900_000_000)
            network.history = history(1_600_000, swing: 1_100_000, seed: 3)
        case let storage as StorageModule:
            storage.space = StorageSpace(total: 494_000_000_000, free: 212_000_000_000)
            storage.speed = .init(incoming: 3_200_000, outgoing: 860_000)
            storage.drives = [("Backup", 2_000, 1_240), ("Photos", 1_000, 385)].map { name, total, free in
                ExternalDrive(
                    id: .init(path: name, fileSystem: []), name: name,
                    space: StorageSpace(total: total * 1_000_000_000, free: free * 1_000_000_000)
                )
            }
        case let power as PowerModule:
            power.watts = 6.4
            power.history = history(6.4, swing: 2.4, seed: 4)
        case let system as SystemModule:
            system.now = DateComponents(calendar: .current, year: 2026, month: 1, day: 9, hour: 9, minute: 41).date
            system.uptime = 3 * 86_400 + 4 * 3_600
        case let processes as ProcessesModule:
            processes.byCPU = [.init(name: "Browser", value: "31%"), .init(name: "Music", value: "6%"), .init(name: "Editor", value: "4%")]
            processes.byMemory = [.init(name: "Browser", value: "1.4 GB"), .init(name: "Editor", value: "0.8 GB"), .init(name: "Music", value: "0.3 GB")]
            processes.seconds = 5
        default: break
        }
    }

    /// Smooth, and ends at `last`.
    private static func history(_ last: Double, swing: Double, seed: Double) -> History {
        var history = History()
        for step in (0..<60).reversed() {
            let x = Double(step)
            let wave = sin(x * 0.31 + seed) * 0.5 + sin(x * 0.83 + seed * 2) * 0.32 + sin(x * 1.9 + seed) * 0.18
            let end = sin(seed) * 0.5 + sin(seed * 2) * 0.32 + sin(seed) * 0.18
            history.append(max(last + (wave - end) * swing, 0))
        }
        return history
    }
}
