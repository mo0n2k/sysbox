import AppKit
import SwiftUI
import Testing
@testable import sysbox

@Suite struct MotionChoiceTests {
    private func theme(_ name: String) -> Theme { NamedTheme.builtIn.first { $0.name == name }!.theme }

    @Test func eachThemeHasTheMotionThatFitsIt() {
        let expected: [String: Theme.Motion] = [
            "neon": .glow, "outline": .gap, "gauge": .sweep, "pixel": .cursor, "terminal": .cursor, "aurora": .drift,
        ]
        for named in NamedTheme.builtIn {
            #expect(named.theme.activeMotion == expected[named.name] ?? .still, "\(named.name)")
            #expect(named.theme.isMadeToMove == (named.name == "aurora"))
        }
    }

    @Test func impossibleChoicesStayStill() {
        var look = theme("outline")
        look.glow = 0.5
        #expect(look.activeMotion == .glow)
        look.motion = .gap
        #expect(look.activeMotion == .still)
        look.motion = .drift
        #expect(look.activeMotion == .still)
        look.motion = .cursor
        #expect(look.activeMotion == .cursor)
        look = theme("neon")
        look.hasShadow = true
        #expect(look.activeMotion == .still)
    }

    @Test func motionSurvivesAFileAndOldFilesFitTheLook() throws {
        let look = Theme(backdrop: .aurora, motion: .sweep)
        #expect(try ThemeFile.read(ThemeFile.data(for: NamedTheme(name: "x", theme: look))).theme == look)
        var old = theme("neon").dictionary
        old["motion"] = nil
        old["backdrop"] = nil
        #expect(Theme(dictionary: old) == theme("neon"))
        #expect(Theme(dictionary: ["motion": "explode", "backdrop": 3]) == Theme())
    }

    @Test(arguments: [(false, false, false, true), (true, false, false, false), (false, true, false, false), (false, false, true, false)])
    func nothingMovesWhenItShouldNot(isLocked: Bool, isLowPower: Bool, reducesMotion: Bool, expected: Bool) {
        #expect(MotionPermit.isGiven(isLocked: isLocked, isLowPower: isLowPower, reducesMotion: reducesMotion) == expected)
    }

    @Test func textStaysReadableOnTheAurora() {
        let look = theme("aurora")
        var brightest = 0.0
        for curtain in 0...1 {
            for x in 0...160 { for y in 0...72 { brightest = max(brightest, Aurora.light(Double(x) / 160, Double(y) / 72, curtain: curtain)) } }
        }
        #expect(brightest > 0.7 && brightest <= 1)
        // Both curtains at their brightest in one place, on a white wallpaper.
        var behind = look.backgroundColor.mixed(with: ThemeColor(red: 1, green: 1, blue: 1), share: 1 - look.opacity)
        for color in [look.accentColor, look.barColor!] { behind = behind.mixed(with: color, share: Aurora.strength * brightest) }
        #expect(look.textColor.contrast(with: behind) >= 4.5)
        #expect(look.accentColor.contrast(with: behind) >= 2.5)
    }

    @Test func theOutlineStartsAfterTheNameAndGoesAllTheWayRound() {
        let rect = CGRect(x: 0, y: 0, width: 200, height: 100)
        for corners in Theme.Corners.allCases {
            for radius in [0.0, 12] {
                let shape = PanelShape(theme: Theme(cornerRadius: radius, corners: corners))
                let whole = OutlineLine(shape: shape, rect: rect, width: 2, open: nil)
                #expect(whole.isClosed)
                #expect(whole.length > 540 && whole.length <= 592.1)
                let open = OutlineLine(shape: shape, rect: rect, width: 2, open: 30...80)
                #expect(!open.isClosed)
                #expect(abs(whole.length - open.length - 50) < 0.5)
                #expect(open.path.currentPoint == CGPoint(x: 30, y: 1))
            }
        }
    }
}

@MainActor
@Suite(.serialized) struct MotionPanelTests {
    let settings = sysbox.Settings(store: MemoryStore())
    let monitor: Monitor
    let panel: DesktopPanel

    init() {
        settings.panelTopLeft = CGPoint(x: 200, y: 700)
        monitor = Monitor(modules: ModuleRegistry.makeAll(), settings: settings)
        panel = DesktopPanel(monitor: monitor, settings: settings)
        panel.window.alphaValue = 0
    }

    private func hide() { panel.panels.values.forEach { $0.hide() } }

    /// How many endless animations a window has.
    private func loops(_ window: NSWindow?) -> Int {
        func count(_ layer: CALayer?) -> Int {
            guard let layer else { return 0 }
            let own = (layer.animationKeys() ?? []).filter { layer.animation(forKey: $0)?.repeatCount == .infinity }.count
            return own + (layer.sublayers ?? []).reduce(0) { $0 + count($1) }
        }
        return count(window?.contentView?.layer)
    }

    private func loops() -> Int { panel.panels.values.reduce(0) { $0 + loops($1.window) + loops($1.halo) } }

    private func setMoving(_ isMoving: Bool) async throws {
        panel.setMoving(isMoving ? Set(panel.panels.values.map(\.window)) : [])
        try await Task.sleep(for: .milliseconds(60))
        panel.panels.values.forEach { $0.window.contentView?.layoutSubtreeIfNeeded() }
    }

    @Test(arguments: [false, true]) func motionRunsOnlyWhileAllowedAndNeverMovesThePanel(isSeparate: Bool) async throws {
        defer { hide() }
        settings.arrangement.isSeparate = isSeparate
        for named in NamedTheme.builtIn {
            settings.theme = named.theme
            settings.isAnimated = false
            panel.update()
            try await setMoving(true)
            // Another theme may move the panels first.
            for _ in 0..<100 where CGDisplayIsAsleep(CGMainDisplayID()) == 0 && isSeparate
                && panel.panels.contains(where: { $0.value.window.frame != panel.placed[$0.key ?? ""] }) { try await Task.sleep(for: .milliseconds(20)) }
            let frames = panel.panels.mapValues(\.window.frame)
            #expect(loops() == 0, "\(named.name) is off")

            settings.isAnimated = true
            panel.update()
            try await setMoving(true)
            let isLooping = ![.still, .sweep].contains(named.theme.activeMotion)
            #expect((loops() > 0) == isLooping, "\(named.name) is on")
            #expect(panel.panels.mapValues(\.window.frame) == frames)

            try await setMoving(false)
            #expect(loops() == 0, "\(named.name) is covered")
            #expect(panel.panels.mapValues(\.window.frame) == frames)
        }
    }

    @Test func theSwitchIsOffUntilSomeoneWantsIt() {
        defer { hide() }
        #expect(!settings.isAnimated)
        let customizer = Customizer(monitor: monitor, settings: settings, panel: panel)
        customizer.pick(NamedTheme.builtIn.first { $0.name == "neon" }!)
        #expect(!settings.isAnimated)
        customizer.pick(NamedTheme.builtIn.first { $0.name == "aurora" }!)
        #expect(settings.isAnimated)
        #expect(settings.setup(for: monitor.modules) == customizer.setup)
        customizer.undo()
        #expect(!settings.isAnimated)
        #expect(settings.theme.activeMotion == .glow)
    }

    @Test func pickingAThemeSetsItsOwnAnimation() throws {
        defer { hide() }
        let customizer = Customizer(monitor: monitor, settings: settings, panel: panel)
        let aurora = try #require(NamedTheme.builtIn.first { $0.name == "aurora" })
        for theme in NamedTheme.builtIn where theme != aurora {
            customizer.pick(aurora)
            #expect(settings.isAnimated)
            customizer.pick(theme)
            #expect(!settings.isAnimated, "\(theme.name)")
            // It stays optional.
            customizer.change { $0.isAnimated = true }
            #expect(settings.isAnimated && settings.theme == theme.theme)
        }
    }

    @Test func aSavedLookKeepsItsAnimation() throws {
        defer { hide() }
        let customizer = Customizer(monitor: monitor, settings: settings, panel: panel)
        let outline = try #require(NamedTheme.builtIn.first { $0.name == "outline" })
        customizer.pick(outline)
        customizer.themeName = "still"
        customizer.saveTheme()
        customizer.change { $0.isAnimated = true }
        customizer.themeName = "moving"
        customizer.saveTheme()
        #expect(settings.savedThemes.map(\.isAnimated) == [false, true])
        customizer.pick(settings.savedThemes[0])
        #expect(!settings.isAnimated)
        customizer.pick(settings.savedThemes[1])
        #expect(settings.isAnimated)
        #expect(try ThemeFile.read(ThemeFile.data(for: settings.savedThemes[1])) == settings.savedThemes[1])
        // Saved by an older version.
        #expect(!NamedTheme(name: "old", theme: outline.theme).isAnimated)
    }

    /// An update changes nothing until a theme is picked.
    @Test func theSwitchFromAnOlderVersionStays() {
        defer { hide() }
        let old = sysbox.Settings(store: MemoryStore(["theme.animated": true, "theme.v1": NamedTheme.builtIn[6].theme.dictionary]))
        _ = Customizer(monitor: monitor, settings: old, panel: panel)
        #expect(old.isAnimated)
    }
}
