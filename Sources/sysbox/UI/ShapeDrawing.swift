import AppKit
import SwiftUI

struct ShapeContents {
    var track: CGPath?
    var solid: CGPath?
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
        view.redraw()
    }
}

/// y points down, as in SwiftUI.
final class ShapeLayerView: NSView {
    var contents: ((CGSize) -> ShapeContents)?
    private let track = CAShapeLayer()
    private let solid = CAShapeLayer()
    private let area = CAShapeLayer()
    private let line = CAShapeLayer()

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        track.fillColor = NSColor(Theme.track).cgColor
        solid.fillColor = NSColor(Theme.accent).cgColor
        area.fillColor = NSColor(Theme.accent.opacity(0.14)).cgColor
        line.fillColor = nil
        line.strokeColor = NSColor(Theme.accent.opacity(0.85)).cgColor
        line.lineWidth = 1
        for shape in [track, solid, area, line] {
            shape.actions = ["path": NSNull(), "contentsScale": NSNull()]
            layer?.addSublayer(shape)
        }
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
        [track, solid, area, line].forEach { $0.contentsScale = scale }
    }

    func redraw() {
        guard let contents, bounds.width > 0, bounds.height > 0 else { return }
        let new = contents(bounds.size)
        for (shape, path) in [(track, new.track), (solid, new.solid), (area, new.area), (line, new.line)]
        where shape.path != path {
            shape.path = path
        }
    }
}
