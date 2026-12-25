import AppKit
import SwiftUI

struct PanelBackground: View {
    let theme: Theme
    /// Shown in the border's gap, if the theme wants that.
    var title: String?
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: theme.cornerRadius, style: .continuous)
        ZStack {
            switch theme.background {
            case .none:
                EmptyView()
            case .frosted where !reduceTransparency:
                FrostedGlass(cornerRadius: theme.cornerRadius, isDark: theme.textColor.luminance > 0.4)
                // Leaves some glass to see even at full strength.
                shape.fill(theme.backgroundColor.color.opacity(theme.opacity * 0.8))
            case .seeThrough where !reduceTransparency:
                shape.fill(theme.backgroundColor.color.opacity(theme.opacity))
            default:
                shape.fill(theme.backgroundColor.color)
            }
            if theme.showsGap {
                GeometryReader { geometry in
                    let title = theme.showsTitle ? title : nil
                    let gap = theme.gap(for: title, width: geometry.size.width)
                    OpenBorder(cornerRadius: theme.cornerRadius, style: theme.borderStyle, gap: gap)
                        .fill(theme.borderColor)
                        .modifier(Outline(color: theme.needsOutline ? theme.outline : nil))
                    if let title {
                        // Half of it is outside the background, so it always needs the outline.
                        Text(title)
                            .font(theme.headerFont)
                            .foregroundStyle(theme.accent)
                            .fixedSize()
                            .modifier(Outline(color: theme.outline))
                            .position(x: (gap.lowerBound + gap.upperBound) / 2, y: theme.borderWidth / 2)
                    }
                }
            } else if theme.border > 0 {
                shape.strokeBorder(theme.borderColor, style: theme.borderStyle)
                    .modifier(Outline(color: theme.needsOutline ? theme.outline : nil))
            }
        }
    }
}

/// A border that is open at the top between two places.
private struct OpenBorder: Shape {
    let cornerRadius: CGFloat
    let style: StrokeStyle
    let gap: ClosedRange<CGFloat>

    func path(in rect: CGRect) -> Path {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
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
            content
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
    let cornerRadius: CGFloat
    let isDark: Bool

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        view.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
        if view.maskImage?.capInsets.left != cornerRadius { view.maskImage = Self.mask(cornerRadius) }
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
