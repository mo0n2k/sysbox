import CoreGraphics

enum ColumnLayout {
    /// Splits modules into columns, in order. Uses the fewest columns that fit in
    /// `limit`, but at least `atLeast` and at most `atMost`, and among those the split with the shortest panel. Of equal splits, the first column is fullest.
    static func split(heights: [CGFloat], spacing: CGFloat, limit: CGFloat, atLeast: Int = 1, atMost: Int = .max) -> [[Int]] {
        guard !heights.isEmpty else { return [] }
        let most = min(max(atMost, 1), heights.count)
        var best = [Array(heights.indices)]
        for count in min(max(atLeast, 1), most)...most {
            best = shortest(heights: heights, spacing: spacing, count: count)
            if tallest(best, heights, spacing) <= limit { break }
        }
        return best
    }

    private static func tallest(_ columns: [[Int]], _ heights: [CGFloat], _ spacing: CGFloat) -> CGFloat {
        columns.map { $0.reduce(0) { $0 + heights[$1] } + spacing * CGFloat($0.count - 1) }.max() ?? 0
    }

    private static func shortest(heights: [CGFloat], spacing: CGFloat, count: Int) -> [[Int]] {
        var best: [[Int]] = []
        func place(from start: Int, into columns: [[Int]]) {
            let left = count - columns.count
            guard left > 1 else {
                let full = columns + [Array(start..<heights.count)]
                if best.isEmpty || tallest(full, heights, spacing) <= tallest(best, heights, spacing) { best = full }
                return
            }
            for end in (start + 1)...(heights.count - left + 1) {
                place(from: end, into: columns + [Array(start..<end)])
            }
        }
        place(from: 0, into: [])
        return best
    }
}
