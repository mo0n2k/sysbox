import AppKit
import SwiftUI

/// Curtains of light behind the stats, in the theme's two colors. They drift slowly,
/// or hang still.
struct Aurora: NSViewRepresentable {
    let theme: Theme
    let shape: PanelShape
    let isMoving: Bool

    /// The strongest that the light gets, so that text stays readable on it.
    nonisolated static let strength = 0.33

    func makeNSView(context: Context) -> AuroraView { AuroraView() }

    func updateNSView(_ view: AuroraView, context: Context) {
        guard view.source?.theme != theme || view.source?.isMoving != isMoving else { return }
        view.source = self
        view.restartNow()
    }

    final class AuroraView: LoopView {
        var source: Aurora?
        private let curtains = [CALayer(), CALayer()]

        override init() {
            super.init()
            curtains.forEach { layer?.addSublayer($0) }
        }

        override func restart() {
            guard let source, let layer else { return }
            layer.masksToBounds = true
            if source.shape.isPlain {
                layer.mask = nil
                layer.cornerRadius = min(source.shape.cornerRadius, bounds.width / 2, bounds.height / 2)
                layer.cornerCurve = .continuous
            } else {
                let mask = CAShapeLayer()
                mask.path = source.shape.path(in: bounds).cgPath
                layer.cornerRadius = 0
                layer.mask = mask
            }
            let theme = source.theme
            let height = min(bounds.height, bounds.width * 1.5)
            for (index, curtain) in curtains.enumerated() {
                let color = index == 0 ? theme.accentColor : theme.barColor ?? theme.accentColor
                curtain.contents = Self.picture(color, index)
                curtain.bounds = CGRect(x: 0, y: 0, width: bounds.width * 1.8, height: height)
                curtain.position = CGPoint(x: bounds.midX, y: height / 2)
                guard source.isMoving else {
                    curtain.removeAllAnimations()
                    continue
                }
                let reach = bounds.width * (index == 0 ? 0.36 : -0.36)
                curtain.add(
                    Loop.animation("position.x", [-reach, reach, -reach].map { bounds.midX + $0 }, seconds: index == 0 ? 46 : 34),
                    forKey: "drift"
                )
                curtain.add(Loop.animation("opacity", [1, 0.45, 1], seconds: index == 0 ? 19 : 13), forKey: "fade")
            }
        }

        private static var pictures: [String: CGImage] = [:]

        /// Small and soft, because it is drawn much larger. Made once per color.
        private static func picture(_ color: ThemeColor, _ index: Int) -> CGImage? {
            let key = color.hex + String(index)
            if let known = pictures[key] { return known }
            let (width, height) = (160, 72)
            var pixels = [UInt8](repeating: 0, count: width * height * 4)
            for y in 0..<height {
                for x in 0..<width {
                    let light = Aurora.light(Double(x) / Double(width - 1), Double(y) / Double(height - 1), curtain: index) * Aurora.strength
                    for (offset, part) in [color.red, color.green, color.blue, 1].enumerated() {
                        pixels[(y * width + x) * 4 + offset] = UInt8((part * light * 255).rounded())
                    }
                }
            }
            let image = pixels.withUnsafeMutableBytes { bytes in
                CGContext(
                    data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                )?.makeImage()
            }
            if pictures.count > 8 { pictures = [:] }
            pictures[key] = image
            return image
        }
    }

    /// How bright a curtain is at a place, from 0 to 1: a wavy lower edge, with
    /// rays that fade upward and away at the sides.
    nonisolated static func light(_ x: Double, _ y: Double, curtain: Int) -> Double {
        let phase = Double(curtain) * 2.1
        let edge = 0.5 + 0.13 * sin(x * 8.2 + phase) + 0.05 * sin(x * 19 + phase * 2) + Double(curtain) * 0.14
        let above = edge - y
        let fade = above > 0 ? exp(-above / 0.3) : exp(above / 0.06)
        let rays = 0.78 + 0.22 * sin(x * 47 + 3 * sin(x * 9 + phase))
        return fade * rays * pow(sin(.pi * min(max(x, 0), 1)), 0.7) * min(y / 0.08, 1)
    }
}
