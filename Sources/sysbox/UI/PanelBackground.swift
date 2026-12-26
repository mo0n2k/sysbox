import AppKit
import SwiftUI

struct PanelBackground: View {
    let theme: Theme
    /// Shown in the border's gap, if the theme wants that.
    var title: String?
    /// Only what can reach out of the panel, without its fill.
    var isHalo = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.motion) private var motion

    var body: some View {
        let shape = PanelShape(theme: theme)
        ZStack {
            if theme.shadowOffset > 0 {
                HardShadow(shape: shape, offset: theme.shadowOffset).fill(.black.opacity(0.6))
            }
            switch theme.background {
            case _ where isHalo, .none:
                EmptyView()
            case .frosted where !reduceTransparency:
                FrostedGlass(shape: shape, isDark: theme.textColor.luminance > 0.4)
                // Leaves some glass to see even at full strength.
                shape.fill(theme.backgroundColor.color.opacity(theme.opacity * 0.8))
            case .seeThrough where !reduceTransparency:
                shape.fill(theme.backgroundColor.color.opacity(theme.opacity))
            default:
                shape.fill(theme.backgroundColor.color)
            }
            if theme.backdrop == .aurora, theme.background != .none, !isHalo {
                Aurora(theme: theme, shape: shape, isMoving: motion == .drift)
            }
            if theme.showsGap {
                GeometryReader { geometry in
                    let title = theme.showsTitle ? title : nil
                    let gap = theme.gap(for: title, width: geometry.size.width)
                    if motion == .gap {
                        TravelingGap(theme: theme, shape: shape, title: title == nil ? nil : gap)
                    } else {
                        border(OpenBorder(shape: shape, style: theme.borderStyle, gap: gap).fill(theme.borderColor))
                    }
                    if let title {
                        // Half of it is outside the background, so it always needs the outline.
                        Text(title)
                            .font(theme.headerFont)
                            .foregroundStyle(theme.accent)
                            .fixedSize()
                            .modifier(Glow(color: theme.accent, strength: theme.glow))
                            .modifier(Outline(color: theme.outline))
                            .kept(motion.isConstant, fits: true)
                            .position(x: (gap.lowerBound + gap.upperBound) / 2, y: theme.borderWidth / 2)
                    }
                }
            } else if motion == .gap {
                TravelingGap(theme: theme, shape: shape, title: nil)
            } else if theme.border > 0 {
                border(shape.strokeBorder(theme.borderColor, style: theme.borderStyle))
            }
        }
    }

    @ViewBuilder
    private func border(_ line: some View) -> some View {
        if motion == .glow, !isHalo {
            Kept(content: line.modifier(Glow(color: theme.borderColor, strength: theme.glow * Loop.faint)))
                .overlay { Kept(content: line.modifier(Glow(color: theme.borderColor, strength: theme.glow)), breathes: true) }
        } else {
            still(line)
        }
    }

    private func still(_ line: some View) -> some View {
        // A dark outline would hide the glow, and a glowing line stands out by itself.
        line.modifier(Glow(color: theme.borderColor, strength: theme.glow))
            .modifier(Outline(color: theme.needsOutline && theme.glow == 0 ? theme.outline : nil))
            .kept(motion.isConstant && theme.hasSoftShadows && !isHalo)
    }
}

/// The part of the glow and shadow that is outside a panel of this size. The panel's own
/// window draws the rest.
struct PanelHalo: View, Equatable {
    var theme: Theme
    var title: String
    var size: CGSize

    var body: some View {
        PanelBackground(theme: theme, title: title, isHalo: true)
            .padding(.top, theme.titleInset)
            .frame(width: size.width, height: size.height)
            .padding(theme.haloRoom)
            .mask { Outside(inset: theme.haloRoom).fill(style: FillStyle(eoFill: true)) }
            .accessibilityHidden(true)
    }

    private struct Outside: Shape {
        let inset: CGFloat

        func path(in rect: CGRect) -> Path {
            Path { path in
                path.addRect(rect)
                path.addRect(rect.insetBy(dx: inset, dy: inset))
            }
        }
    }
}

/// The outline of a panel: rounded or stepped corners, and a straight or torn bottom.
struct PanelShape: InsettableShape, Equatable {
    static let toothHeight: CGFloat = 6
    private static let toothWidth: CGFloat = 9

    let cornerRadius: CGFloat
    var corners = Theme.Corners.rounded
    var isTorn = false
    private var inset: CGFloat = 0

    init(theme: Theme) {
        cornerRadius = theme.cornerRadius
        corners = theme.corners
        isTorn = theme.isTorn
    }

    var isPlain: Bool { corners == .rounded && !isTorn }

    func inset(by amount: CGFloat) -> PanelShape {
        var shape = self
        shape.inset += amount
        return shape
    }

    func path(in rect: CGRect) -> Path {
        if isPlain { return RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).inset(by: inset).path(in: rect) }
        let area = rect.insetBy(dx: inset, dy: inset)
        guard area.width > 0, area.height > 0 else { return Path() }
        // From the top left, clockwise. Each corner runs from its first side to its second.
        var path = Path()
        path.move(to: CGPoint(x: area.minX, y: area.midY))
        corner(&path, CGPoint(x: area.minX, y: area.minY), from: CGVector(dx: 0, dy: 1), to: CGVector(dx: 1, dy: 0))
        corner(&path, CGPoint(x: area.maxX, y: area.minY), from: CGVector(dx: -1, dy: 0), to: CGVector(dx: 0, dy: 1))
        if isTorn {
            let count = max((rect.width / Self.toothWidth).rounded(), 1)
            let width = area.width / count
            let top = area.maxY - Self.toothHeight
            path.addLine(to: CGPoint(x: area.maxX, y: top))
            for tooth in 0..<Int(count) {
                let right = area.maxX - CGFloat(tooth) * width
                path.addLine(to: CGPoint(x: right - width / 2, y: area.maxY))
                path.addLine(to: CGPoint(x: right - width, y: top))
            }
        } else {
            corner(&path, CGPoint(x: area.maxX, y: area.maxY), from: CGVector(dx: 0, dy: -1), to: CGVector(dx: -1, dy: 0))
            corner(&path, CGPoint(x: area.minX, y: area.maxY), from: CGVector(dx: 1, dy: 0), to: CGVector(dx: 0, dy: -1))
        }
        path.closeSubpath()
        return path
    }

    private func corner(_ path: inout Path, _ point: CGPoint, from: CGVector, to: CGVector) {
        func at(_ first: CGFloat, _ second: CGFloat) -> CGPoint {
            CGPoint(x: point.x + from.dx * first + to.dx * second, y: point.y + from.dy * first + to.dy * second)
        }
        switch corners {
        case .rounded:
            path.addArc(tangent1End: point, tangent2End: at(0, cornerRadius + 1), radius: max(cornerRadius - inset, 0))
        case .pixel:
            let step = (cornerRadius / 3).rounded()
            for corner in [at(2 * step, 0), at(2 * step, step), at(step, step), at(step, 2 * step), at(0, 2 * step)] {
                path.addLine(to: corner)
            }
        }
    }
}

/// Only the part that the panel doesn't cover, so that it doesn't darken a see-through one.
private struct HardShadow: Shape {
    let shape: PanelShape
    let offset: CGFloat

    func path(in rect: CGRect) -> Path {
        let panel = shape.path(in: rect)
        return panel.offsetBy(dx: offset, dy: offset).subtracting(panel)
    }
}

/// A line between two stats.
struct SeparatorLine: View {
    let theme: Theme

    var body: some View {
        Line().stroke(theme.text.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: theme.separator == .dashed ? [5, 4] : []))
            .frame(height: 1)
            .accessibilityHidden(true)
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            Path { path in
                path.move(to: CGPoint(x: rect.minX, y: rect.midY))
                path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            }
        }
    }
}

/// Light around text and lines that don't change, so it is drawn only once.
struct Glow: ViewModifier {
    let color: Color
    let strength: Double

    func body(content: Content) -> some View {
        if strength > 0 {
            content
                .shadow(color: color.opacity(strength), radius: 2)
                .shadow(color: color.opacity(strength * 0.8), radius: 6)
        } else {
            content
        }
    }
}

/// A border that is open at the top between two places.
private struct OpenBorder: Shape {
    let shape: PanelShape
    let style: StrokeStyle
    let gap: ClosedRange<CGFloat>

    func path(in rect: CGRect) -> Path {
        shape
            .inset(by: style.lineWidth / 2)
            .path(in: rect)
            .strokedPath(style)
            .subtracting(Path(CGRect(
                x: rect.minX + gap.lowerBound, y: rect.minY - 1, width: gap.upperBound - gap.lowerBound,
                height: style.lineWidth + 2
            )))
    }
}

/// Keeps text and lines readable where the wallpaper shows through.
struct Outline: ViewModifier {
    let color: Color?

    func body(content: Content) -> some View {
        if let color {
            // One shadow for everything. Otherwise SwiftUI gives each text its own, which made
            // the outline theme fifteen times as much work to draw as the others.
            content
                .compositingGroup()
                .shadow(color: color, radius: 0.6)
                .shadow(color: color.opacity(0.9), radius: 1.5)
                .shadow(color: color.opacity(0.6), radius: 5)
        } else {
            content
        }
    }
}

/// Blurs what is behind the window. macOS does the work, outside this app.
private struct FrostedGlass: NSViewRepresentable {
    let shape: PanelShape
    let isDark: Bool

    func makeNSView(context: Context) -> GlassView { GlassView(shape) }

    func updateNSView(_ view: GlassView, context: Context) {
        view.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
        view.shape = shape
    }

    final class GlassView: NSVisualEffectView {
        var shape: PanelShape { didSet { if shape != oldValue { updateMask() } } }

        init(_ shape: PanelShape) {
            self.shape = shape
            super.init(frame: .zero)
            material = .hudWindow
            blendingMode = .behindWindow
            state = .active
            updateMask()
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError() }

        override func setFrameSize(_ size: NSSize) {
            let changed = size != frame.size
            super.setFrameSize(size)
            if changed, !shape.isPlain { updateMask() }
        }

        private func updateMask() {
            if shape.isPlain {
                maskImage = Self.mask(shape.cornerRadius)
            } else if bounds.width > 0, bounds.height > 0 {
                let path = shape.path(in: CGRect(origin: .zero, size: bounds.size)).cgPath
                maskImage = NSImage(size: bounds.size, flipped: true) { _ in
                    NSGraphicsContext.current?.cgContext.addPath(path)
                    NSGraphicsContext.current?.cgContext.fillPath()
                    return true
                }
            }
        }

        /// A stretchable rounded rectangle.
        private static func mask(_ radius: CGFloat) -> NSImage {
            let side = radius * 2 + 1
            let image = NSImage(size: CGSize(width: side, height: side), flipped: false) { rect in
                NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
                return true
            }
            image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
            image.resizingMode = .stretch
            return image
        }
    }
}
