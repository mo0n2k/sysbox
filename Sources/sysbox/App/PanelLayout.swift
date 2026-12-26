import CoreGraphics

/// Keeps separate panels apart when their sizes change, for example with another theme.
///
/// The user's own layout is `places`: where each panel was put, and how large it was then. What
/// the desktop shows is always worked out from that and never replaces it, so
/// going back to the old sizes brings back the old layout.
enum PanelLayout {
    /// Two panels that the user put on top of each other, or closer than the gap.
    struct Pair: Hashable {
        let first, second: String

        init(_ a: String, _ b: String) { (first, second) = (min(a, b), max(a, b)) }
    }

    static func closePairs(_ frames: [String: CGRect]) -> Set<Pair> {
        let ids = frames.keys.sorted()
        return Set(ids.indices.flatMap { index in
            ids[..<index].filter { PanelPlacement.isTooClose(frames[$0]!, frames[ids[index]]!) }.map { Pair($0, ids[index]) }
        })
    }

    /// Panels with these sizes on the desktop. Neighbors keep their distance and order, panels at an edge
    /// stay at it, and any that would still come too close move as little as possible. `overlaps` may
    /// stay until one of the two changes its size.
    static func arrange(_ sizes: [String: CGSize], places: [String: CGRect], overlaps: Set<Pair>, screens: [CGRect]) -> [String: CGRect] {
        var onScreen: [Int: [String: CGRect]] = [:]
        for (id, place) in places where sizes[id] != nil {
            let origin = PanelPlacement.origin(savedTopLeft: CGPoint(x: place.minX, y: place.maxY), size: place.size, screens: screens)
            let frame = CGRect(origin: origin, size: place.size)
            guard let screen = PanelPlacement.screen(for: frame, screens: screens) else { continue }
            onScreen[screens.firstIndex(of: screen)!, default: [:]][id] = frame
        }
        var frames: [String: CGRect] = [:]
        for (index, places) in onScreen {
            let screen = screens[index]
            let wanted = follow(places, sizes: sizes, screen: screen)
            let allowed = overlaps.filter { pair in
                [pair.first, pair.second].allSatisfy { id in places[id].map { isSame($0.size, sizes[id]!) } == true }
            }
            frames.merge(separated(wanted, allowed: allowed, screen: screen)) { $1 }
        }
        return frames
    }

    private static func isSame(_ a: CGSize, _ b: CGSize) -> Bool { abs(a.width - b.width) < 0.5 && abs(a.height - b.height) < 0.5 }

    // MARK: Neighbors

    /// Something along one axis, which may get another length.
    private struct Item {
        var start, end, length: CGFloat
    }

    /// The same layout with new sizes.
    private static func follow(_ places: [String: CGRect], sizes: [String: CGSize], screen: CGRect) -> [String: CGRect] {
        // Panels with the same left edge are a column and stay one.
        let ids = places.keys.sorted { (places[$0]!.minX, $0) < (places[$1]!.minX, $1) }
        var columns: [[String]] = []
        for id in ids {
            if let first = columns.last?.first, places[id]!.minX - places[first]!.minX <= 1 {
                columns[columns.count - 1].append(id)
            } else {
                columns.append([id])
            }
        }
        let columnItems = columns.map { column in
            Item(
                start: places[column[0]]!.minX, end: column.map { places[$0]!.maxX }.max()!, length: column.map { sizes[$0]!.width }.max()!
            )
        }
        let lefts = moved(columnItems, from: screen.minX, to: screen.maxX) { _, _ in true }

        // From the top down, so y is turned around.
        let rows = ids.map { Item(start: -places[$0]!.maxY, end: -places[$0]!.minY, length: sizes[$0]!.height) }
        let tops = moved(rows, from: -screen.maxY, to: -screen.minY) { a, b in
            let (a, b) = (places[ids[a]]!, places[ids[b]]!)
            return min(a.maxX, b.maxX) - max(a.minX, b.minX) > 1
        }
        var frames: [String: CGRect] = [:]
        for (index, column) in columns.enumerated() {
            for id in column {
                let size = sizes[id]!
                let x = lefts[index] + places[id]!.minX - columnItems[index].start
                frames[id] = CGRect(x: x, y: -tops[ids.firstIndex(of: id)!] - size.height, width: size.width, height: size.height)
            }
        }
        return frames
    }

    /// New starts for items along one axis. Neighbors keep their distance, and each chain of them keeps
    /// the end that is at the edge of the screen, its middle if that is centered, or else its start.
    private static func moved(_ items: [Item], from low: CGFloat, to high: CGFloat, areNeighbors: (Int, Int) -> Bool) -> [CGFloat] {
        let gap = PanelPlacement.gap, margin = PanelPlacement.margin
        let order = items.indices.sorted { (items[$0].start, $0) < (items[$1].start, $1) }
        var starts = items.map(\.start)
        var chain = Array(items.indices)
        for (position, index) in order.enumerated() {
            var start: CGFloat?
            for other in order[..<position] where areNeighbors(other, index) {
                let distance = items[index].start - items[other].end
                guard distance >= gap - 1, distance <= 2 * gap + 1 else { continue }
                start = max(start ?? -.infinity, starts[other] + items[other].length + distance)
                let (old, new) = (chain[index], chain[other])
                chain = chain.map { $0 == old ? new : $0 }
            }
            if let start { starts[index] = start }
        }
        for name in Set(chain) {
            let members = items.indices.filter { chain[$0] == name }
            func ends(_ start: (Int) -> CGFloat, _ end: (Int) -> CGFloat) -> (CGFloat, CGFloat) {
                (members.map(start).min()!, members.map(end).max()!)
            }
            let old = ends({ items[$0].start }, { items[$0].end })
            let new = ends({ starts[$0] }, { starts[$0] + items[$0].length })
            var shift = old.0 - new.0
            if abs(old.0 - low - margin) > 1 {
                if abs(old.1 - high + margin) <= 1 {
                    shift = old.1 - new.1
                } else if abs(old.0 + old.1 - low - high) <= 2 {
                    shift = (old.0 + old.1 - new.0 - new.1) / 2
                }
            }
            // Fully on the screen, and not closer to its edge than before if there is room.
            let isInside = old.0 >= low + margin - 1 && old.1 <= high - margin + 1 && new.1 - new.0 <= high - low - 2 * margin
            let edge = isInside ? margin : 0
            shift = max(min(shift, high - edge - new.1), low + edge - new.0)
            for member in members { starts[member] += shift }
        }
        return starts
    }

    // MARK: Spacing

    /// Moves panels that are too close to another one to the nearest free place, from top to bottom.
    /// When that fails, all of them are lined up in columns. Only when even that
    /// doesn't fit do some overlap, but they always stay on the screen.
    private static func separated(_ wanted: [String: CGRect], allowed: Set<Pair>, screen: CGRect) -> [String: CGRect] {
        var frames: [String: CGRect] = [:]
        var isFull = false
        for id in wanted.keys.sorted(by: { (wanted[$1]!.maxY, wanted[$0]!.minX, $0) < (wanted[$0]!.maxY, wanted[$1]!.minX, $1) }) {
            let frame = CGRect(origin: PanelPlacement.keepInside(wanted[id]!, screen: screen), size: wanted[id]!.size)
            let isFree = frames.allSatisfy { !PanelPlacement.isTooClose($1, frame) || allowed.contains(Pair($0, id)) }
            if isFree {
                frames[id] = frame
            } else if let place = PanelPlacement.nearest(to: frame, others: Array(frames.values), screen: screen) {
                frames[id] = place
            } else {
                frames[id] = frame
                isFull = true
            }
        }
        return isFull ? linedUp(wanted, screen: screen) ?? frames : frames
    }

    /// Columns from the side where most panels are. `nil` if they don't fit.
    static func linedUp(_ wanted: [String: CGRect], screen: CGRect) -> [String: CGRect]? {
        let gap = PanelPlacement.gap
        let area = screen.insetBy(dx: PanelPlacement.margin, dy: PanelPlacement.margin)
        let isRight = wanted.values.reduce(0) { $0 + $1.midX - screen.midX } > 0
        let side: CGFloat = isRight ? -1 : 1
        let ids = wanted.keys.sorted { (side * wanted[$0]!.minX, -wanted[$0]!.maxY, $0) < (side * wanted[$1]!.minX, -wanted[$1]!.maxY, $1) }
        let width = wanted.values.map(\.width).max() ?? 0
        var bottoms: [CGFloat] = []
        var frames: [String: CGRect] = [:]
        for id in ids {
            let size = wanted[id]!.size
            var column = bottoms.firstIndex { $0 - gap - size.height >= area.minY - 1 }
            if column == nil {
                bottoms.append(area.maxY + gap)
                column = bottoms.count - 1
            }
            let x = isRight ? area.maxX - width - CGFloat(column!) * (width + gap) : area.minX + CGFloat(column!) * (width + gap)
            let frame = CGRect(x: x, y: bottoms[column!] - gap - size.height, width: size.width, height: size.height)
            guard area.insetBy(dx: -1, dy: -1).contains(frame) else { return nil }
            bottoms[column!] = frame.minY
            frames[id] = frame
        }
        return frames
    }
}
