import CoreGraphics

/// Decides where the panel goes. Coordinates are AppKit's: y points up.
enum PanelPlacement {
    static let margin: CGFloat = 24

    /// The screen that shows most of the frame, or the closest one if none does.
    static func screen(for frame: CGRect, screens: [CGRect]) -> CGRect? {
        func overlap(_ screen: CGRect) -> CGFloat {
            let shared = screen.intersection(frame)
            return shared.isNull ? 0 : shared.width * shared.height
        }
        func distance(_ screen: CGRect) -> CGFloat {
            hypot(screen.midX - frame.midX, screen.midY - frame.midY)
        }
        return screens.min { (-overlap($0), distance($0)) < (-overlap($1), distance($1)) }
    }

    /// Uses the saved corner if the panel would still be reachable there, else the
    /// top right of the main screen. `screens` are visible frames, main screen first.
    static func origin(savedTopLeft: CGPoint?, size: CGSize, screens: [CGRect]) -> CGPoint {
        if let saved = savedTopLeft {
            let origin = CGPoint(x: saved.x, y: saved.y - size.height)
            let frame = CGRect(origin: origin, size: size)
            let reachable = screens.contains { screen in
                let overlap = screen.intersection(frame)
                return !overlap.isNull && overlap.width >= 60 && overlap.height >= 60
            }
            if reachable { return origin }
        }
        guard let main = screens.first else { return .zero }
        return CGPoint(x: main.maxX - size.width - margin, y: main.maxY - size.height - margin)
    }
}
