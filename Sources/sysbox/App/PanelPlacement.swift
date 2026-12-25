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

    /// Moves the frame just enough to be fully on the screen, top left first.
    static func keepInside(_ frame: CGRect, screen: CGRect) -> CGPoint {
        CGPoint(
            x: max(screen.minX, min(frame.minX, screen.maxX - frame.width)),
            y: min(screen.maxY - frame.height, max(frame.minY, screen.minY))
        )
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
            if reachable, let screen = screen(for: frame, screens: screens) {
                return keepInside(frame, screen: screen)
            }
        }
        guard let main = screens.first else { return .zero }
        return CGPoint(x: main.maxX - size.width - margin, y: main.maxY - size.height - margin)
    }

    // MARK: Separate panels

    struct Panel {
        var id: String
        var size: CGSize
        var savedTopLeft: CGPoint?
    }

    static let gap: CGFloat = 12

    /// Panels with a saved place go there, and new ones into free space next to `start`,
    /// from top to bottom. With `avoidsOverlap`, a panel that has grown over another
    /// one, or has lost its place, makes room.
    static func arrange(_ panels: [Panel], start: CGPoint, screens: [CGRect], avoidsOverlap: Bool) -> [String: CGRect] {
        var frames: [String: CGRect] = [:]
        func top(_ panel: Panel) -> CGFloat { panel.savedTopLeft?.y ?? 0 }
        let saved = panels.filter { $0.savedTopLeft != nil }.sorted { (top($1), $0.id) < (top($0), $1.id) }
        for panel in saved {
            var frame = CGRect(origin: .zero, size: panel.size)
            frame.origin = origin(savedTopLeft: panel.savedTopLeft, size: panel.size, screens: screens)
            if avoidsOverlap, overlaps(frame, frames.values), let screen = screen(for: frame, screens: screens) {
                frame = snapped(frame, others: Array(frames.values), screen: screen)
            }
            frames[panel.id] = frame
        }
        for panel in panels where panel.savedTopLeft == nil {
            var frame = CGRect(origin: .zero, size: panel.size)
            frame.origin = origin(savedTopLeft: start, size: panel.size, screens: screens)
            if let screen = screen(for: frame, screens: screens) {
                frame = free(frame, others: Array(frames.values), screen: screen)
            }
            frames[panel.id] = frame
        }
        return frames
    }

    /// The nearest place at the screen's edges or next to another panel, without overlap.
    static func snapped(_ frame: CGRect, others: [CGRect], screen: CGRect) -> CGRect {
        let area = screen.insetBy(dx: margin, dy: margin)
        let size = frame.size
        let xs = [area.minX, area.maxX - size.width, area.midX - size.width / 2]
            + others.flatMap { [$0.minX, $0.maxX - size.width, $0.maxX + gap, $0.minX - gap - size.width] }
        let ys = [area.minY, area.maxY - size.height, area.midY - size.height / 2]
            + others.flatMap { [$0.minY, $0.maxY - size.height, $0.maxY + gap, $0.minY - gap - size.height] }
        let places = places(xs: xs, ys: ys, size: size, others: others, area: area)
        func distance(_ place: CGRect) -> CGFloat { hypot(place.minX - frame.minX, place.minY - frame.minY) }
        return places.min { distance($0) < distance($1) } ?? CGRect(origin: keepInside(frame, screen: screen), size: size)
    }

    /// Below the other panels, or in the next column when there is no room.
    private static func free(_ frame: CGRect, others: [CGRect], screen: CGRect) -> CGRect {
        let size = frame.size
        let xs = [frame.minX] + others.flatMap { [$0.minX, $0.maxX + gap, $0.minX - gap - size.width] }
        let ys = [frame.minY] + others.flatMap { [$0.minY - gap - size.height, $0.maxY - size.height] }
        let places = places(xs: xs, ys: ys, size: size, others: others, area: screen)
        return places.min { (abs($0.minX - frame.minX), -$0.maxY) < (abs($1.minX - frame.minX), -$1.maxY) } ?? frame
    }

    private static func places(xs: [CGFloat], ys: [CGFloat], size: CGSize, others: [CGRect], area: CGRect) -> [CGRect] {
        Set(xs).flatMap { x in Set(ys).map { y in CGRect(origin: CGPoint(x: x, y: y), size: size) } }
            .filter { area.insetBy(dx: -1, dy: -1).contains($0) && !overlaps($0, others) }
    }

    private static func overlaps(_ frame: CGRect, _ others: some Sequence<CGRect>) -> Bool {
        others.contains { $0.insetBy(dx: 1, dy: 1).intersects(frame) }
    }
}
