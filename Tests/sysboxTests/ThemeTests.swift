import AppKit
import SwiftUI
import Testing
@testable import sysbox

@Suite struct ThemeFileTests {
    private func file(_ values: [String: Any]) throws -> Data { try JSONSerialization.data(withJSONObject: values) }
    private func problem(_ data: Data) -> ThemeFile.Problem? {
        do throws(ThemeFile.Problem) { _ = try ThemeFile.read(data) } catch { return error }
        return nil
    }

    @Test(arguments: NamedTheme.builtIn.indices)
    func everyBuiltInThemeSurvivesAFileAndTheSettings(index: Int) throws {
        let theme = NamedTheme.builtIn[index]
        #expect(try ThemeFile.read(ThemeFile.data(for: theme)) == theme)
        #expect(Theme(dictionary: theme.theme.dictionary) == theme.theme)
        #expect(theme.theme.isReadable)
    }

    @Test func everyOutlineSettingSurvivesAFile() throws {
        let theme = Theme(
            cornerRadius: 0, hasGap: true, hasTitle: true, gapPlace: .right, gapSize: 2.5, borderWidth: 3, isDashed: true
        )
        #expect(try ThemeFile.read(ThemeFile.data(for: NamedTheme(name: "x", theme: theme))).theme == theme)
        // A theme from before these settings.
        let old = Theme(dictionary: ["border": 0.9, "borderGap": true, "borderGapPlace": "below", "borderWidth": 99.0])
        #expect(old == Theme(border: 0.9, hasGap: true, borderWidth: 4))
    }

    @Test func filesHoldOnlyTheLook() throws {
        let data = try ThemeFile.data(for: NamedTheme(name: "mine", theme: Theme()))
        let keys = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any]).keys
        #expect(Set(keys) == Set(Theme().dictionary.keys).union(["sysboxTheme", "name"]))
    }

    @Test func numbersAreBroughtIntoRange() throws {
        let theme = try ThemeFile.read(file([
            "sysboxTheme": 1, "opacity": -5, "cornerRadius": 1e300, "textSize": 0, "spacing": 99, "width": 1e9, "border": 7,
        ])).theme
        #expect(theme.opacity == 0.1)
        #expect(theme.cornerRadius == 32)
        #expect(theme.textSize == 9)
        #expect(theme.spacing == 1.6)
        #expect(theme.width == 2)
        #expect(theme.border == 1)
    }

    @Test func damagedAndUnknownValuesAreIgnored() throws {
        let new = try ThemeFile.read(file([
            "sysboxTheme": 1, "name": "  a\u{0}b\n\u{1B}[31m  ", "background": "lava", "accentColor": "red", "textColor": "#12345G",
            "backgroundColor": ["#000000"], "opacity": "half", "font": 3, "script": "rm", "nested": ["deep": ["deeper": 1]],
        ]))
        #expect(new == NamedTheme(name: "ab[31m", theme: Theme()))
        #expect(try ThemeFile.read(file(["sysboxTheme": 1, "name": String(repeating: "x", count: 5000)])).name.count == 40)
        #expect(try ThemeFile.read(file(["sysboxTheme": 1, "name": " \n"])).name == "imported")
    }

    @Test func otherFilesAreRefused() throws {
        #expect(problem(Data()) == .notATheme)
        #expect(problem(Data([0xFF, 0xD8, 0x00])) == .notATheme)
        #expect(problem(Data("[1, 2]".utf8)) == .notATheme)
        #expect(problem(Data(String(repeating: "[", count: 60_000).utf8)) == .notATheme)
        #expect(problem(try file(["name": "x"])) == .notATheme)
        #expect(problem(try file(["sysboxTheme": 2])) == .tooNew)
        #expect(problem(Data(count: ThemeFile.maximumBytes + 1)) == .tooLarge)
    }

    @Test func colors() {
        #expect(ThemeColor(hex: "#9ED1FA")?.hex == "#9ED1FA")
        for bad in ["9ED1FA", "#9ED1F", "#9ED1FAA", "#+12345", "#ÀÀÀ", ""] { #expect(ThemeColor(hex: bad) == nil) }
        let black = ThemeColor(red: 0, green: 0, blue: 0)
        let white = ThemeColor(red: 5, green: 1, blue: .infinity)
        #expect(white == ThemeColor(red: 1, green: 1, blue: 0))
        #expect(abs(black.contrast(with: ThemeColor(red: 1, green: 1, blue: 1)) - 21) < 0.01)
    }

    @Test func unreadableTextIsNoticed() {
        var theme = Theme()
        theme.textColor = theme.backgroundColor
        #expect(!theme.isReadable)
        theme.background = .none
        #expect(theme.isReadable)
        #expect(theme.needsOutline)
    }
}

@MainActor
@Suite struct ThemeViewTests {
    nonisolated static let themes = NamedTheme.builtIn.map(\.theme) + Theme.Typeface.allCases.flatMap { typeface in
        [(9.0, 0.5, 0.85), (18.0, 1.6, 2.0), (13.0, 1.0, 1.0)].map {
            Theme(typeface: typeface, textSize: $0.0, spacing: $0.1, width: $0.2)
        }
    }

    /// The window's size is worked out from these heights, so they must be exact.
    @Test(arguments: ThemeViewTests.themes.indices)
    func calculatedSizesMatchTheRealOnes(index: Int) {
        let theme = Self.themes[index]
        for module in ModuleRegistry.makeAll() {
            for element in module.elements {
                let view = ElementView(element: element)
                    .font(theme.font).frame(width: theme.columnWidth).environment(\.theme, theme)
                let size = NSHostingView(rootView: view).fittingSize
                #expect(size == CGSize(width: theme.columnWidth, height: element.kind.height(theme)), "\(module.id).\(element.id)")
            }
        }
    }

    @Test(arguments: ThemeViewTests.themes.indices)
    func calculatedPanelSizesMatchTheRealOnes(index: Int) {
        let modules = ModuleRegistry.makeAll()
        for hasTitle in [false, true] {
            for isSeparate in [false, true] {
                var theme = Self.themes[index]
                (theme.border, theme.hasGap, theme.hasTitle) = (0.5, true, hasTitle)
                var setup = PanelSetup(modules: modules.map { PanelSetup.Module($0, isOn: true) })
                setup.theme = theme
                setup.arrangement.isSeparate = isSeparate
                let blocks = PanelBlock.all(in: setup, modules: modules)
                #expect(blocks.contains { $0.elements.contains { $0.id == "title" } } == !(hasTitle && isSeparate))
                let columns = [Array(blocks.prefix(6)), Array(blocks.dropFirst(6))]
                let view = NSHostingView(rootView: PanelView(columns: columns, theme: theme, isSeparate: isSeparate))
                #expect(view.fittingSize == PanelMetrics(theme: theme, isSeparate: isSeparate).size(of: columns))
            }
        }
    }

    @Test func theGapFitsItsTitleAndStaysOffTheCorners() {
        for size in [9.0, 11, 18] {
            for radius in [0.0, 8, 32] {
                for width in [0.85, 1, 2] {
                    let theme = Theme(cornerRadius: radius, border: 0.9, hasGap: true, hasTitle: true, textSize: size, width: width)
                    let panel = theme.columnWidth + 2 * theme.padding
                    let gap = theme.gap(for: "temperature", width: panel)
                    let text = FontCache.width(of: "temperature", theme.typeface, size: size * 13 / 11, weight: .medium)
                    #expect(gap.lowerBound >= radius)
                    #expect(gap.upperBound <= panel - radius)
                    #expect(abs(gap.upperBound - gap.lowerBound - min(text + 12, panel - 2 * max(radius, theme.padding - 6))) < 0.001)
                    if radius <= 12 { #expect(gap.lowerBound + 6 == theme.padding) }
                }
            }
        }
        #expect(!Theme(border: 0, hasGap: true, hasTitle: true).showsTitle)
        #expect(!Theme(dictionary: ["border": 0.5]).showsGap)
    }

    @Test func theGapGoesWhereItIsPut() {
        var theme = Theme(cornerRadius: 0, border: 1, hasGap: true)
        for size in [0.5, 1, 4] {
            theme.gapSize = size
            theme.gapPlace = .left
            let left = theme.gap(for: nil, width: 250)
            theme.gapPlace = .right
            let right = theme.gap(for: nil, width: 250)
            theme.gapPlace = .center
            let center = theme.gap(for: nil, width: 250)
            #expect(abs(left.upperBound - left.lowerBound - 40 * size) < 0.001)
            #expect(abs(left.lowerBound + right.upperBound - 250) < 0.001)
            #expect(abs(center.lowerBound + center.upperBound - 250) < 0.001)
        }
        // Never wider than the panel.
        #expect(theme.gap(for: String(repeating: "long", count: 30), width: 250) == 12...238)
    }

    @Test func pairValuesFitTheirSlotsInEveryFont() {
        let bytes = stride(from: 0.0, to: 11.9, by: 0.05).map { pow(10, $0) }
        for typeface in Theme.Typeface.allCases {
            func check(_ widest: String, _ texts: [String]) {
                let slot = FontCache.width(of: widest, typeface, size: 11)
                for text in Set(texts) {
                    #expect(FontCache.width(of: text, typeface, size: 11) <= slot, "\(typeface) \(text)")
                }
            }
            check("88.8 MB/s", bytes.map { Format.shortSpeed($0) } + bytes.map { Format.shortSpeed($0 / 8, unit: .bits) } + ["n/a"])
            check("88.8 MB", bytes.map { Format.shortBytes($0) })
            check("188°C", (0...120).flatMap { [Format.temperature(Double($0)), Format.temperature(Double($0), unit: .fahrenheit)] } + ["idle"])
            check("8.88 GHz", stride(from: 0.0, to: 5000, by: 7).map { Format.clock(megahertz: $0) })
        }
    }

    /// SYSBOX_SNAPSHOT_THEMES saves every built-in theme on a light, a dark and a busy
    /// wallpaper. Frosted glass is drawn by macOS on the real desktop, so it is missing here.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["SYSBOX_SNAPSHOT_THEMES"] != nil))
    func renderThemes() async throws {
        let modules = ModuleRegistry.makeAll().filter { ["cpu", "ram", "network"].contains($0.id) }
        modules.lazy.compactMap { $0 as? NetworkModule }.first?.hidesAddress = true
        for _ in 0..<20 {
            modules.forEach { $0.refresh() }
            try await Task.sleep(for: .milliseconds(100))
        }
        let setup = PanelSetup(modules: modules.map { module in
            var entry = PanelSetup.Module(module, isOn: true)
            entry.shown = entry.shown.filter { !["performanceClock", "efficiencyClock", "address", "swap", "pressure"].contains($0) }
            return entry
        })
        let columns = [PanelBlock.all(in: setup, modules: modules)]
        var separate = setup
        separate.arrangement.isSeparate = true
        separate.theme = NamedTheme.builtIn[6].theme
        let blocks = [PanelBlock.all(in: separate, modules: modules)]
        var large = separate.theme
        var sharp = NamedTheme.builtIn[6].theme
        (sharp.cornerRadius, sharp.borderWidth, sharp.gapPlace) = (0, 2, .center)
        var dashed = NamedTheme.builtIn[7].theme
        (dashed.border, dashed.hasGap, dashed.hasTitle, dashed.isDashed, dashed.gapPlace, dashed.gapSize) = (0.9, true, false, true, .right, 2)
        (large.textSize, large.cornerRadius, large.background, large.width) = (15, 26, .seeThrough, 0.85)
        let sheet = VStack(spacing: 0) {
            ForEach(0..<3, id: \.self) { wallpaper in
                HStack(alignment: .top, spacing: 24) {
                    ForEach(NamedTheme.builtIn.suffix(3)) { PanelView(columns: columns, theme: $0.theme) }
                    PanelView(columns: blocks, theme: separate.theme, isSeparate: true)
                    PanelView(columns: columns, theme: large)
                    PanelView(columns: columns, theme: sharp)
                    PanelView(columns: columns, theme: dashed)
                    ForEach(NamedTheme.builtIn.prefix(3)) { PanelView(columns: columns, theme: $0.theme) }
                }
                .padding(24)
                .background {
                    switch wallpaper {
                    case 0: Color(white: 0.96)
                    case 1: Color(white: 0.05)
                    default:
                        VStack(spacing: 0) {
                            ForEach(0..<24, id: \.self) { row in
                                HStack(spacing: 0) {
                                    ForEach(0..<130, id: \.self) { column in
                                        Color(hue: Double((row * 7 + column * 13) % 20) / 20, saturation: 0.7, brightness: (row + column) % 2 == 0 ? 0.95 : 0.35)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        let view = NSHostingView(rootView: sheet)
        view.frame = CGRect(origin: .zero, size: view.fittingSize)
        let window = NSWindow(contentRect: view.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = view
        view.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(300))
        let image = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: image)
        let path = try #require(ProcessInfo.processInfo.environment["SYSBOX_SNAPSHOT_THEMES"])
        try #require(image.representation(using: .png, properties: [:])).write(to: URL(filePath: path))
    }
}
