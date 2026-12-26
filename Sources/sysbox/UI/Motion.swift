import AppKit
import SwiftUI

/// Whether a panel may move now. Off while it can't be seen.
@MainActor
@Observable
final class MotionState {
    var isOn = false
}

private struct MotionKey: EnvironmentKey {
    static let defaultValue = Theme.Motion.still
}

private struct HasCursorKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// What moves right now.
    var motion: Theme.Motion {
        get { self[MotionKey.self] }
        set { self[MotionKey.self] = newValue }
    }

    var hasCursor: Bool {
        get { self[HasCursorKey.self] }
        set { self[HasCursorKey.self] = newValue }
    }
}

/// Core Animation runs these, outside this app. Every frame makes macOS draw the panel
/// again, so few frames matter more than anything else.
enum Loop {
    static let frames = CAFrameRateRange(minimum: 8, maximum: 15, preferred: 10)

    static func animation(_ keyPath: String, _ values: [Any], seconds: Double, isSmooth: Bool = true, isStepped: Bool = false) -> CAAnimation {
        let animation = CAKeyframeAnimation(keyPath: keyPath)
        animation.values = values
        animation.duration = seconds
        animation.calculationMode = isStepped ? .discrete : .linear
        if isSmooth, !isStepped {
            animation.timingFunctions = Array(repeating: CAMediaTimingFunction(name: .easeInEaseOut), count: values.count - 1)
        }
        animation.repeatCount = .infinity
        animation.isRemovedOnCompletion = false
        animation.preferredFrameRateRange = frames
        // The same place in the loop everywhere, so that several panels move together.
        animation.timeOffset = CACurrentMediaTime().truncatingRemainder(dividingBy: seconds)
        return animation
    }

    static let breath = 7.0
    /// How weak a breathing glow gets.
    static let faint = 0.35
}

/// A layer view that starts its loops again whenever it needs them.
class LoopView: NSView {
    init() {
        super.init(frame: .zero)
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    /// Lay out the layers and add their loops, replacing the old ones.
    func restart() {}

    override func setFrameSize(_ size: NSSize) {
        let changed = size != frame.size
        super.setFrameSize(size)
        if changed { restartNow() }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        restartNow()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        restartNow()
    }

    func restartNow() {
        guard bounds.width > 0, bounds.height > 0 else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        restart()
        CATransaction.commit()
    }

    var scale: CGFloat { window?.backingScaleFactor ?? 2 }
}

/// A small block after the first heading, as in a terminal.
struct BlinkingCursor: NSViewRepresentable {
    let color: Color

    func makeNSView(context: Context) -> CursorView { CursorView() }

    func updateNSView(_ view: CursorView, context: Context) { view.layer?.backgroundColor = NSColor(color).cgColor }

    final class CursorView: LoopView {
        override func restart() { layer?.add(Loop.animation("opacity", [1, 0], seconds: 1.4, isStepped: true), forKey: "loop") }
    }
}

/// Something with soft shadows, kept as a picture until it changes. Without this, macOS
/// blurs every shadow again for each frame of anything that moves in the same panel.
struct Kept<Content: View>: NSViewRepresentable {
    let content: Content
    /// As high as its content, instead of filling the space it gets.
    var fits = false
    /// Fades in and out.
    var breathes = false

    func makeNSView(context: Context) -> KeptView { KeptView(NSHostingView(rootView: inside(context)), breathes: breathes) }

    func updateNSView(_ view: KeptView, context: Context) {
        (view.content as? NSHostingView<Inside>)?.rootView = inside(context)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: KeptView, context: Context) -> CGSize? {
        guard fits else { return nil }
        let size = nsView.content.fittingSize
        return CGSize(width: proposal.width ?? size.width, height: size.height)
    }

    private func inside(_ context: Context) -> Inside { Inside(content: content, environment: context.environment) }

    private struct Inside: View {
        let content: Content
        let environment: EnvironmentValues
        /// The one from outside can be from before the panel was on a screen.
        @Environment(\.displayScale) private var scale

        var body: some View { content.environment(\.displayScale, scale).environment(\.self, environment) }
    }
}

final class KeptView: LoopView {
    let content: NSView
    private let breathes: Bool

    init(_ content: NSView, breathes: Bool) {
        self.content = content
        self.breathes = breathes
        super.init()
        addSubview(content)
    }

    override func restart() {
        content.frame = bounds
        layer?.shouldRasterize = true
        layer?.rasterizationScale = scale
        if breathes { layer?.add(Loop.animation("opacity", [0, 0.75, 0], seconds: Loop.breath), forKey: "loop") }
    }
}

extension View {
    @ViewBuilder
    func kept(_ isKept: Bool, fits: Bool = false) -> some View {
        if isKept { Kept(content: self, fits: fits) } else { self }
    }
}

/// The panel's outline with an opening that goes round it slowly. Dashes march instead.
struct TravelingGap: NSViewRepresentable {
    let theme: Theme
    let shape: PanelShape
    /// Where the panel's name is.
    let title: ClosedRange<CGFloat>?

    func makeNSView(context: Context) -> GapView { GapView() }

    func updateNSView(_ view: GapView, context: Context) {
        guard view.source?.theme != theme || view.source?.title != title else { return }
        view.source = self
        view.restartNow()
    }

    final class GapView: LoopView {
        static let speed = 36.0
        var source: TravelingGap?
        /// The outline, on soft dark lines where it needs those to stand out.
        private let lines = [CAShapeLayer(), CAShapeLayer(), CAShapeLayer()]

        override init() {
            super.init()
            for line in lines {
                line.fillColor = nil
                layer?.addSublayer(line)
            }
        }

        override func restart() {
            guard let source else { return }
            let theme = source.theme
            let line = OutlineLine(shape: source.shape, rect: bounds, width: theme.borderWidth, open: source.title)
            let gap = theme.travelingGap
            let pattern = theme.isDashed ? theme.borderStyle.dash : [line.isClosed ? max(line.length - gap, 1) : line.length, gap]
            let period = pattern.reduce(0, +)
            let loop = Loop.animation("lineDashPhase", [period, 0], seconds: period / (theme.isDashed ? 12 : Self.speed), isSmooth: false)
            for (index, layer) in lines.enumerated() {
                let isShade = index < 2
                layer.isHidden = isShade && !theme.needsOutline
                layer.contentsScale = scale
                layer.path = line.path
                layer.lineWidth = theme.borderWidth + [5, 2, 0][index]
                layer.strokeColor = NSColor(isShade ? theme.outline.opacity([0.14, 0.4][index]) : theme.borderColor).cgColor
                layer.lineDashPattern = pattern.map { $0 as NSNumber }
                if layer.isHidden { layer.removeAnimation(forKey: "loop") } else { layer.add(loop, forKey: "loop") }
            }
        }
    }
}

/// The middle of a panel's outline as one line, clockwise.
struct OutlineLine {
    let path: CGPath
    let length: Double
    /// Open where the panel's name is.
    let isClosed: Bool

    init(shape: PanelShape, rect: CGRect, width: CGFloat, open: ClosedRange<CGFloat>?) {
        var points: [CGPoint] = []
        shape.inset(by: width / 2).path(in: rect).cgPath.flattened(threshold: 0.1).applyWithBlock { element in
            if element.pointee.type == .moveToPoint || element.pointee.type == .addLineToPoint { points.append(element.pointee.points[0]) }
        }
        if points.first == points.last, points.count > 1 { points.removeLast() }
        // y points down, so a positive area is clockwise.
        let area = points.indices.reduce(0) { sum, index in
            let (a, b) = (points[index], points[(index + 1) % points.count])
            return sum + a.x * b.y - b.x * a.y
        }
        if area < 0 { points.reverse() }
        var isClosed = true
        let top = rect.minY + width / 2
        if let open, let index = points.indices.first(where: { index in
            let (a, b) = (points[index], points[(index + 1) % points.count])
            return abs(a.y - top) < 0.1 && abs(b.y - top) < 0.1 && a.x <= rect.minX + open.lowerBound && b.x >= rect.minX + open.upperBound
        }) {
            points = [CGPoint(x: rect.minX + open.upperBound, y: top)] + points[(index + 1)...] + points[...index]
                + [CGPoint(x: rect.minX + open.lowerBound, y: top)]
            isClosed = false
        }
        let line = CGMutablePath()
        if points.count > 1 {
            line.addLines(between: points)
            if isClosed { line.closeSubpath() }
        }
        let ends = isClosed ? Array(points.dropFirst()) + points.prefix(1) : Array(points.dropFirst())
        length = zip(points, ends).reduce(0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) }
        path = line
        self.isClosed = isClosed
    }
}
