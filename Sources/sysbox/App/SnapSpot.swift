import CoreGraphics

/// The places the panel can snap to: the corners and the middle of each edge.
enum SnapSpot: String, CaseIterable {
    case topLeft, top, topRight, left, right, bottomLeft, bottom, bottomRight

    /// Where a panel of this size goes on a screen with this visible frame.
    func origin(size: CGSize, screen: CGRect) -> CGPoint {
        let area = screen.insetBy(dx: PanelPlacement.margin, dy: PanelPlacement.margin)
        let x = switch self {
        case .topLeft, .left, .bottomLeft: area.minX
        case .top, .bottom: area.midX - size.width / 2
        case .topRight, .right, .bottomRight: area.maxX - size.width
        }
        let y = switch self {
        case .topLeft, .top, .topRight: area.maxY - size.height
        case .left, .right: area.midY - size.height / 2
        case .bottomLeft, .bottom, .bottomRight: area.minY
        }
        // A panel that doesn't fit keeps its top left corner visible.
        return CGPoint(
            x: size.width > area.width ? area.minX : x,
            y: size.height > area.height ? area.maxY - size.height : y
        )
    }

    static func nearest(to frame: CGRect, screen: CGRect) -> SnapSpot {
        func distance(_ spot: SnapSpot) -> CGFloat {
            let origin = spot.origin(size: frame.size, screen: screen)
            return hypot(origin.x - frame.minX, origin.y - frame.minY)
        }
        return allCases.min { distance($0) < distance($1) }!
    }
}
