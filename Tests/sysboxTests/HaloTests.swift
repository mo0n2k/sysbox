import AppKit
import SwiftUI
import Testing
@testable import sysbox

/// Glow and shadow are drawn around the panel, and must never move or resize it.
@MainActor
@Suite(.serialized) struct HaloTests {
    let settings: sysbox.Settings
    let panel: DesktopPanel

    init() {
        settings = sysbox.Settings(store: MemoryStore())
        settings.panelTopLeft = CGPoint(x: 200, y: 700)
        panel = DesktopPanel(monitor: Monitor(modules: ModuleRegistry.makeAll(), settings: settings), settings: settings)
        panel.window.alphaValue = 0
    }

    private func hide() { panel.panels.values.forEach { $0.hide() } }
    private var frames: [String?: CGRect] { panel.panels.mapValues(\.window.frame) }

    private static let outline = NamedTheme.builtIn.first { $0.name == "outline" }!.theme

    private static var themes: [Theme] {
        var themes = NamedTheme.builtIn.map(\.theme)
        for radius in [0.0, 8, 24] {
            for corners in Theme.Corners.allCases {
                var theme = outline
                theme.cornerRadius = radius
                theme.corners = corners
                themes.append(theme)
                theme.background = .solid
                theme.isTorn = true
                themes.append(theme)
            }
        }
        return themes
    }

    /// Every effect on a theme, starting with none.
    private static func effects(on theme: Theme) -> [Theme] {
        [(0, false), (0.01, false), (0.5, false), (1, false), (0, true), (0.01, true), (1, true), (0, false)].map {
            var theme = theme
            (theme.glow, theme.hasShadow) = $0
            return theme
        }
    }

    private func expectStillFrames(_ comment: Comment, themes: [Theme] = [HaloTests.outline]) {
        for theme in themes {
            var first: [String?: CGRect]?
            for variant in Self.effects(on: theme) {
                settings.theme = variant
                panel.update()
                #expect(frames == first ?? frames, comment)
                first = first ?? frames
                for shown in panel.panels.values {
                    let halo = shown.halo
                    #expect((halo != nil) == (variant.haloRoom > 0))
                    guard let halo else { continue }
                    #expect(halo.frame == shown.window.frame.insetBy(dx: -variant.haloRoom, dy: -variant.haloRoom))
                    #expect(halo.ignoresMouseEvents && halo.alphaValue == 0 && halo.level == shown.window.level)
                    #expect(halo.parent == shown.window)
                }
            }
        }
    }

    @Test func effectsNeverMoveAnyTheme() {
        defer { hide() }
        settings.snapsToEdges = false
        expectStillFrames("one panel", themes: Self.themes)
    }

    @Test func effectsNeverMoveASnappedPanel() {
        defer { hide() }
        settings.snapsToEdges = true
        for spot in SnapSpot.allCases {
            settings.snapSpot = spot
            expectStillFrames("\(spot)")
        }
    }

    @Test(arguments: [2, 3]) func effectsNeverChangeColumns(count: Int) {
        defer { hide() }
        settings.arrangement.columns = count
        panel.update()
        let columns = panel.columns.map { $0.map(\.id) }
        expectStillFrames("columns", themes: [Self.outline, NamedTheme.builtIn.last!.theme])
        #expect(panel.columns.map { $0.map(\.id) } == columns)
    }

    @Test(arguments: [true, false]) func effectsNeverMoveSeparatePanels(snaps: Bool) {
        defer { hide() }
        settings.snapsToEdges = snaps
        settings.arrangement.isSeparate = true
        expectStillFrames("separate", themes: [Self.outline, NamedTheme.builtIn.last!.theme])
        #expect(panel.panels.count > 1)
        hide()
        #expect(panel.panels.values.allSatisfy { $0.halo == nil && !$0.window.isVisible })
    }

    @Test func theHaloFollowsItsPanel() throws {
        defer { hide() }
        settings.theme = NamedTheme.builtIn.first { $0.name == "neon" }!.theme
        panel.update()
        let halo = try #require(panel.panels[nil]?.halo)
        let before = halo.frame
        panel.window.setFrameOrigin(CGPoint(x: panel.window.frame.minX + 40, y: panel.window.frame.minY - 30))
        #expect(halo.frame == before.offsetBy(dx: 40, dy: -30))
    }

    /// The panel and what is behind it look like one picture, and nothing is cut off.
    @Test func panelAndHaloFitTogether() throws {
        for named in NamedTheme.builtIn {
            for glow in [0, 1.0] {
                var theme = named.theme
                if theme.background == .frosted { theme.background = .seeThrough }  // Needs a real screen.
                theme.glow = glow
                theme.hasShadow = true
                guard theme.haloRoom > 0 else { continue }
                let size = CGSize(width: 250, height: 120), room = theme.haloRoom
                let box = Color.clear.padding(.top, theme.titleInset).background {
                    PanelBackground(theme: theme, title: "sysbox").padding(.top, theme.titleInset)
                }.frame(width: size.width, height: size.height)
                let halo = PanelHalo(theme: theme, title: "sysbox", size: size)
                let one = try pixels(box.padding(room)), two = try pixels(ZStack { halo; box.clipped() })
                #expect(one.count == two.count)
                let difference = zip(one, two).map { abs(Int($0) - Int($1)) }.max() ?? 255
                #expect(difference <= 3, "\(named.name), glow \(glow): \(difference)")
                #expect(try edge(halo) <= 5, "\(named.name), glow \(glow) is cut off")
            }
        }
    }

    private func bitmap(_ view: some View) throws -> NSBitmapImageRep {
        let host = NSHostingView(rootView: view)
        host.frame = CGRect(origin: .zero, size: host.fittingSize)
        host.layoutSubtreeIfNeeded()
        let image = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: image)
        return image
    }

    private func pixels(_ view: some View) throws -> [UInt8] {
        let image = try bitmap(view)
        return Array(UnsafeBufferPointer(start: try #require(image.bitmapData), count: image.bytesPerRow * image.pixelsHigh))
    }

    /// The strongest pixel, from 0 to 255, on the edge of the view.
    private func edge(_ halo: PanelHalo) throws -> Int {
        guard halo.theme.glow > 0 else { return 0 }  // The shadow ends exactly there.
        let image = try bitmap(halo), right = image.pixelsWide - 1, bottom = image.pixelsHigh - 1
        func alpha(_ x: Int, _ y: Int) -> Int { Int(((image.colorAt(x: x, y: y)?.alphaComponent ?? 1) * 255).rounded()) }
        return max((0...right).map { max(alpha($0, 0), alpha($0, bottom)) }.max()!, (0...bottom).map { max(alpha(0, $0), alpha(right, $0)) }.max()!)
    }
}
