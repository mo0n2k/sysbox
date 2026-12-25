import CoreGraphics

/// Where a dragged part would land.
struct DropSlot: Equatable {
    /// It goes before the item that is now at this position.
    var index: Int
    /// Where to draw the insertion line.
    var line: CGRect

    /// `frames` are in panel order, column after column.
    static func nearest(to point: CGPoint, in frames: [CGRect]) -> DropSlot? {
        guard let column = frames.min(by: { distance($0, point.x) < distance($1, point.x) }) else { return nil }
        let indices = frames.indices.filter { abs(frames[$0].midX - column.midX) < 1 }
        guard let first = indices.first, let last = indices.last else { return nil }
        let index = indices.first { point.y < frames[$0].midY } ?? last + 1
        let y = if index == first {
            frames[first].minY - 5
        } else if index > last {
            frames[last].maxY + 5
        } else {
            (frames[index - 1].maxY + frames[index].minY) / 2
        }
        return DropSlot(index: index, line: CGRect(x: column.minX, y: y - 1, width: column.width, height: 2))
    }

    private static func distance(_ frame: CGRect, _ x: CGFloat) -> CGFloat {
        max(frame.minX - x, x - frame.maxX, 0)
    }
}
