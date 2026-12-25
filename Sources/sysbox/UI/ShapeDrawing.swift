import AppKit
import SwiftUI

struct ShapeContents {
    var track: CGPath?
    var solid: CGPath?
    var red: CGPath?
    var area: CGPath?
    var line: CGPath?
}

/// Draws bars and graphs with Core Animation layers. SwiftUI's `Canvas` gives each
/// drawing its own Metal surface, which cost a third of the app's CPU time.
struct ShapeDrawing: NSViewRepresentable {
    let contents: (CGSize) -> ShapeContents

    func makeNSView(context: Context) -> ShapeLayerView { ShapeLayerView() }

    func updateNSView(_ view: ShapeLayerView, context: Context) {
        view.contents = contents
        view.setColors(accent: context.environment.theme.drawing, track: context.environment.theme.track)
        view.redraw()
    }
}

/// y points down, as in SwiftUI.
final class ShapeLayerView: NSView {
    var contents: ((CGSize) -> ShapeContents)?
    private let track = CAShapeLayer()
    private let solid = CAShapeLayer()
    private let red = CAShapeLayer()
    private let area = CAShapeLayer()
    private let line = CAShapeLayer()

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        line.fillColor = nil
        line.lineWidth = 1
        red.fillColor = NSColor(Theme.red.color).cgColor
        for shape in [track, solid, red, area, line] {
            shape.actions = ["path", "contentsScale", "fillColor", "strokeColor"].reduce(into: [:]) { $0[$1] = NSNull() }
            layer?.addSublayer(shape)
        }
    }

    private var colors: [Color] = []

    func setColors(accent: Color, track trackColor: Color) {
        guard colors != [accent, trackColor] else { return }
        colors = [accent, trackColor]
        track.fillColor = NSColor(trackColor).cgColor
        solid.fillColor = NSColor(accent).cgColor
        area.fillColor = NSColor(accent.opacity(0.14)).cgColor
        line.strokeColor = NSColor(accent.opacity(0.85)).cgColor
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }

    override func setFrameSize(_ size: NSSize) {
        super.setFrameSize(size)
        redraw()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        let scale = window?.backingScaleFactor ?? 2
        [track, solid, red, area, line].forEach { $0.contentsScale = scale }
    }

    func redraw() {
        guard let contents, bounds.width > 0, bounds.height > 0 else { return }
        let new = contents(bounds.size)
        for (shape, path) in [(track, new.track), (solid, new.solid), (red, new.red), (area, new.area), (line, new.line)]
        where shape.path != path {
            shape.path = path
        }
    }
}
