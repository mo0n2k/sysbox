import AppKit
import SwiftUI
import Testing
@testable import sysbox

/// Soft shadows are the most work to draw, by far.
@MainActor
@Suite(.serialized) struct ShadowTests {
    let modules = ModuleRegistry.makeAll()

    /// The built-in looks, and others that anyone can make from them.
    private static var looks: [Theme] {
        NamedTheme.builtIn.map(\.theme).flatMap { theme in
            var glowing = theme
            glowing.glow = 0.75
            var clear = theme
            clear.background = .none
            var faint = theme
            faint.background = .seeThrough
            faint.opacity = 0.2
            faint.glow = 0.5
            return [theme, glowing, clear, faint]
        }
    }

    private func show(_ theme: Theme, isMoving: Bool, isSeparate: Bool = false) -> NSWindow {
        var setup = PanelSetup(modules: modules.map { PanelSetup.Module($0, isOn: ["cpu", "ram", "network"].contains($0.id)) })
        setup.theme = theme
        setup.arrangement.isSeparate = isSeparate
        let motion = MotionState()
        motion.isOn = isMoving
        let view = NSHostingView(rootView: PanelView(
            columns: [PanelBlock.all(in: setup, modules: modules)], theme: theme, isSeparate: isSeparate, motion: motion
        ))
        let window = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = view
        window.setContentSize(view.fittingSize)
        settle(window)
        return window
    }

    private func settle(_ window: NSWindow) {
        window.contentView?.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
    }

    /// Layers with a shadow that aren't part of a kept picture.
    private func shadows(in layer: CALayer?) -> Int {
        guard let layer, !layer.shouldRasterize else { return 0 }
        return (layer.shadowOpacity > 0 ? 1 : 0) + (layer.sublayers ?? []).reduce(0) { $0 + shadows(in: $1) }
    }

    private func texts(in layer: CALayer, root: CALayer) -> [CGRect] {
        let own = "\(type(of: layer))".contains("Drawing") ? [layer.convert(layer.bounds, to: root)] : []
        return own + (layer.sublayers ?? []).flatMap { texts(in: $0, root: root) }
    }

    @Test(arguments: [false, true]) func nothingIsBlurredForEachFrame(isSeparate: Bool) {
        for theme in Self.looks where theme.activeMotion.isConstant {
            #expect(shadows(in: show(theme, isMoving: true, isSeparate: isSeparate).contentView?.layer) == 0, "\(theme)")
        }
    }

    @Test func aStillOutlineHasOnlyAFewShadows() {
        let outline = NamedTheme.builtIn.first { $0.name == "outline" }!.theme
        let count = shadows(in: show(outline, isMoving: false).contentView?.layer)
        #expect(count > 0 && count <= 9)
    }

    @Test(arguments: [false, true]) func keepingAPictureMovesNothing(isSeparate: Bool) throws {
        for theme in Self.looks where theme.activeMotion.isConstant {
            let places = try [false, true].map { isMoving in
                let layer = try #require(show(theme, isMoving: isMoving, isSeparate: isSeparate).contentView?.layer)
                return (layer.bounds.size, texts(in: layer, root: layer).sorted { ($0.minY, $0.minX) < ($1.minY, $1.minX) })
            }
            #expect(!places[0].1.isEmpty)
            #expect(places[0] == places[1], "\(theme)")
        }
    }

    @Test func numbersInAKeptPictureStillChange() throws {
        let window = show(NamedTheme.builtIn.first { $0.name == "outline" }!.theme, isMoving: true)
        let layer = try #require(window.contentView?.layer)
        let before = texts(in: layer, root: layer).map(\.width).reduce(0, +)
        modules.forEach(Sample.fill)
        settle(window)
        #expect(texts(in: layer, root: layer).map(\.width).reduce(0, +) != before)
    }
}
