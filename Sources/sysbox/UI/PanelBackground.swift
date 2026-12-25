import AppKit
import SwiftUI

struct PanelBackground: View {
    let theme: Theme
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
            if theme.border > 0 { shape.strokeBorder(theme.borderColor) }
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
