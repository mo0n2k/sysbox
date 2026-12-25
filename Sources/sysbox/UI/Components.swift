import SwiftUI

// Every piece has a fixed height and values are right-aligned in a fixed-width
// panel, so changing numbers never move anything else.

/// Rows that belong together, spaced like the rows around them.
struct Rows<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.theme) private var theme

    var body: some View { VStack(spacing: theme.rowSpacing) { content } }
}

struct StatHeader: View {
    let label: String
    let value: String
    @Environment(\.theme) private var theme
    @Environment(\.hidesNames) private var hidesNames
    @Environment(\.hasCursor) private var hasCursor

    var body: some View {
        HStack(spacing: 0) {
            if !hidesNames {
                Text(label).foregroundStyle(theme.accent).modifier(Glow(color: theme.accent, strength: theme.glow))
                    .overlay(alignment: .trailing) {
                        if hasCursor {
                            let width = (theme.textSize * 0.6).rounded()
                            BlinkingCursor(color: theme.accent).frame(width: width, height: theme.textSize).offset(x: width + 5)
                        }
                    }
            }
            Spacer(minLength: 0)
            Text(value)
        }
        .font(theme.headerFont)
        .lineLimit(1)
        .frame(height: theme.headerHeight)
    }
}

/// The space between a name and its value, with dots if the theme wants them.
private struct Leader: View {
    @Environment(\.theme) private var theme

    var body: some View {
        if theme.hasLeaders {
            // Longer than any row and cut off, so that the dots of all rows line up.
            Color.clear.frame(minWidth: 8, maxWidth: .infinity)
                .overlay(alignment: .leading) {
                    Text(" " + String(repeating: ".", count: 90)).foregroundStyle(theme.dimText.opacity(0.7)).fixedSize()
                }
                .clipped()
                .padding(.trailing, 6)
                .accessibilityHidden(true)
        } else {
            Spacer(minLength: 8)
        }
    }
}

struct StatRow: View {
    let label: String
    let value: String
    /// A small mark in front of the value.
    var symbol: String?
    var truncation = Text.TruncationMode.tail
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 0) {
            Text(label).foregroundStyle(theme.dimText).truncationMode(truncation)
                .layoutPriority(theme.hasLeaders ? 0.5 : 0)
            if value.isEmpty { Spacer(minLength: 0) } else { Leader() }
            if let symbol {
                Image(systemName: symbol).font(.system(size: theme.textSize * 0.8)).foregroundStyle(theme.drawing)
                    .padding(.trailing, 4)
            }
            Text(value).layoutPriority(1)
        }
        .lineLimit(1)
        .frame(height: theme.rowHeight)
    }
}

/// Places for things that come and go. There are always as many, so the panel doesn't jump.
struct Places<Item, Content: View>: View {
    let items: [Item]
    let count: Int
    /// As in `StatElement.Kind.meters`.
    var rows = 1
    /// Shown when there are no items.
    let note: String
    @ViewBuilder let content: (Item) -> Content
    @Environment(\.theme) private var theme

    var body: some View {
        list.frame(height: StatElement.Kind.meters(count, rows: rows).height(theme), alignment: .top)
    }

    /// Exactly as high when every place is taken.
    var list: PlaceList<Item, Content> { PlaceList(items: items, count: count, note: note, content: content) }
}

struct PlaceList<Item, Content: View>: View {
    let items: [Item]
    let count: Int
    let note: String
    let content: (Item) -> Content
    @Environment(\.theme) private var theme

    /// The items with a place of their own, and how many are left out.
    nonisolated static func fit(_ items: [Item], count: Int) -> (shown: ArraySlice<Item>, hidden: Int) {
        guard items.count > count else { return (items[...], 0) }
        return (items.prefix(count - 1), items.count - count + 1)
    }

    var body: some View {
        let (shown, hidden) = Self.fit(items, count: count)
        VStack(spacing: theme.rowSpacing) {
            ForEach(0..<shown.count, id: \.self) { place in
                VStack(spacing: theme.meterSpacing) { content(shown[place]) }
            }
            if shown.isEmpty || hidden > 0 { StatRow(label: hidden > 0 ? "+\(hidden) more" : note, value: "") }
        }
    }
}

struct TemperatureRow: View {
    let label: String
    let celsius: Double?
    var isIdle = false
    @Environment(\.display) private var display

    var body: some View {
        StatRow(label: label, value: isIdle ? "idle" : Format.temperature(celsius, unit: display.temperature))
    }
}

struct SpeedRow: View {
    let label: String
    let bytesPerSecond: Double?
    @Environment(\.display) private var display

    var body: some View {
        StatRow(label: label, value: Format.speed(bytesPerSecond, unit: display.speed))
    }
}

/// Two values on one line, such as "41 KB/s up / 2.14 MB/s down". Every value has a
/// slot as wide as its widest text, so nothing moves. The line shrinks to fit the panel.
struct PairRow: View {
    struct Value {
        let text: String
        let name: String
        let widest: String
    }

    var label: String?
    let first: Value
    let second: Value
    @Environment(\.theme) private var theme

    var body: some View {
        let texts = [first.widest, " \(first.name) / ", second.widest, " \(second.name)"] + (label.map { [$0 + "  "] } ?? [])
        let widths = texts.map { FontCache.width(of: $0, theme.typeface, size: theme.textSize) }
        let scale = min(1, theme.columnWidth / widths.reduce(0, +))
        HStack(spacing: 0) {
            if let label { Text(label).foregroundStyle(theme.dimText) }
            Spacer(minLength: 0)
            Text(first.text).frame(width: widths[0] * scale, alignment: .trailing)
            Text(texts[1]).foregroundStyle(theme.dimText)
            Text(second.text).frame(width: widths[2] * scale, alignment: .trailing)
            Text(texts[3]).foregroundStyle(theme.dimText)
        }
        .font(scale < 1 ? Font(FontCache.font(theme.typeface, size: theme.textSize * scale)) : theme.font)
        .lineLimit(1)
        .fixedSize(horizontal: false, vertical: true)
        .frame(height: theme.rowHeight)
    }
}

struct SpeedPairRow: View {
    let first: (bytesPerSecond: Double?, name: String)
    let second: (bytesPerSecond: Double?, name: String)
    @Environment(\.display) private var display

    var body: some View {
        PairRow(first: value(first), second: value(second))
    }

    private func value(_ speed: (bytesPerSecond: Double?, name: String)) -> PairRow.Value {
        PairRow.Value(text: Format.shortSpeed(speed.bytesPerSecond, unit: display.speed), name: speed.name, widest: "88.8 MB/s")
    }
}

struct TemperaturePairRow: View {
    let reading: TemperatureReader.Reading
    @Environment(\.display) private var display

    var body: some View {
        PairRow(
            first: .init(text: Format.temperature(reading.cpu, unit: display.temperature), name: "cpu", widest: "188°C"),
            second: .init(
                text: reading.isGPUAsleep ? "idle" : Format.temperature(reading.gpu, unit: display.temperature),
                name: "gpu", widest: "188°C"
            )
        )
    }
}

struct CoreGroupRow: View {
    let group: CoreGroup
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 0) {
            Text(group.label).foregroundStyle(theme.dimText).fixedSize(horizontal: theme.hasLeaders, vertical: false)
            Leader()
            CoreBars(cores: group.cores)
            Text(Format.percent(group.average))
                .frame(width: FontCache.width(of: " 100%", theme.typeface, size: theme.textSize) + 6, alignment: .trailing)
        }
        .frame(height: theme.rowHeight)
    }
}

struct ThinBar: View {
    let fraction: Double?
    /// Whether a high value is a warning.
    var hasRedZone = true
    @Environment(\.theme) private var theme
    @Environment(\.motion) private var motion

    var body: some View {
        let value = fraction.map { min(max($0, 0), 1) }
        ShapeDrawing(sweep: motion == .sweep ? ShapeDrawing.Sweep(value: value) { contents($1, $0) } : nil) { contents($0, value) }
            .frame(height: theme.barHeight)
            .accessibilityHidden(true)
    }

    private func contents(_ size: CGSize, _ value: Double?) -> ShapeContents {
        let split = theme.hasRedZone && hasRedZone ? Theme.redZone : 1
        guard theme.bars == .smooth else {
            let gap: CGFloat = theme.bars == .blocks ? 2 : 1.5
            let cells = Cells(length: size.width, cell: theme.bars == .blocks ? size.height : 3, gap: gap)
            func path(_ range: Range<Int>) -> CGPath {
                cells.path(range) { CGRect(x: $0, y: 0, width: $1, height: size.height) }
            }
            let (solid, red) = cells.lit(value ?? 0, split: split)
            return ShapeContents(track: path(solid.count + red.count..<cells.count), solid: path(solid), red: path(red))
        }
        func bar(_ width: CGFloat) -> CGPath {
            let radius = min(width, size.height) / 2
            return CGPath(
                roundedRect: CGRect(x: 0, y: 0, width: width, height: size.height),
                cornerWidth: radius, cornerHeight: radius, transform: nil
            )
        }
        let solid = value.map { bar(size.width * $0) }
        guard let solid, let value, value > split else { return ShapeContents(track: bar(size.width), solid: solid) }
        let start = size.width * split
        let end = CGPath(rect: CGRect(x: start, y: 0, width: size.width - start, height: size.height), transform: nil)
        return ShapeContents(track: bar(size.width), solid: solid.subtracting(end), red: solid.intersection(end))
    }
}

/// Splits a bar into equal cells that fill it exactly.
struct Cells {
    let count: Int
    private let size: CGFloat
    private let gap: CGFloat

    init(length: CGFloat, cell: CGFloat, gap: CGFloat) {
        count = max(Int((length + gap) / (cell + gap)), 1)
        size = (length - CGFloat(count - 1) * gap) / CGFloat(count)
        self.gap = gap
    }

    /// The cells that are on: first the normal ones, then those above `split`.
    func lit(_ value: Double, split: Double) -> (solid: Range<Int>, red: Range<Int>) {
        let lit = Int((min(max(value, 0), 1) * Double(count)).rounded())
        let end = min(lit, Int((split * Double(count)).rounded()))
        return (0..<end, end..<lit)
    }

    /// `rect` gets where a cell starts and how long it is.
    func path(_ range: Range<Int>, _ rect: (CGFloat, CGFloat) -> CGRect) -> CGPath {
        let path = CGMutablePath()
        for index in range { path.addRect(rect(CGFloat(index) * (size + gap), size)) }
        return path
    }
}

/// One small upright bar per core.
struct CoreBars: View {
    let cores: [Double?]
    @Environment(\.theme) private var theme
    private var barWidth: CGFloat { (theme.rowHeight * 5 / 14).rounded() }
    private var gap: CGFloat { (theme.rowHeight * 4 / 14).rounded() }

    var body: some View {
        ShapeDrawing { size in
            let track = CGMutablePath()
            let solid = CGMutablePath()
            let red = CGMutablePath()
            let split = theme.hasRedZone ? Theme.redZone : 1
            for (index, core) in cores.enumerated() {
                let x = CGFloat(index) * (barWidth + gap)
                guard theme.bars == .smooth else {
                    let cells = Cells(length: size.height, cell: theme.bars == .blocks ? 3 : 1.5, gap: 1)
                    let width = barWidth
                    func path(_ range: Range<Int>) -> CGPath {
                        cells.path(range) { CGRect(x: x, y: size.height - $0 - $1, width: width, height: $1) }
                    }
                    let lit = cells.lit(core ?? 0, split: split)
                    track.addPath(path(lit.solid.count + lit.red.count..<cells.count))
                    solid.addPath(path(lit.solid))
                    red.addPath(path(lit.red))
                    continue
                }
                track.addRect(CGRect(x: x, y: 0, width: barWidth, height: size.height))
                let height = size.height * min(max(core ?? 0, 0), 1)
                let above = max(height - size.height * split, 0)
                solid.addRect(CGRect(x: x, y: size.height - height + above, width: barWidth, height: height - above))
                if above > 0 { red.addRect(CGRect(x: x, y: size.height - height, width: barWidth, height: above)) }
            }
            return ShapeContents(track: track, solid: solid, red: red)
        }
        .frame(width: CGFloat(cores.count) * (barWidth + gap) - gap, height: theme.rowHeight - 2)
        .accessibilityHidden(true)
    }
}

/// A line graph from 0 to 1. With `leastTop` it goes up to the highest visible value
/// instead, but at least to `leastTop`, so that low values look low.
/// The newest reading is on the right; gaps stay empty.
struct HistoryGraph: View {
    let history: History
    var leastTop: Double?
    @Environment(\.display) private var display
    @Environment(\.theme) private var theme

    var body: some View {
        let readings = display.graphReadings
        ShapeDrawing { size in
            let values = history.values.suffix(readings)
            let top = leastTop.map { max($0, values.lazy.compactMap { $0 }.max() ?? 0) } ?? 1
            let step = size.width / CGFloat(max(readings - 1, 1))
            if theme.graph != .line { return Self.columns(values, top: top, readings: readings, size: size, isBlocky: theme.graph == .blocks) }
            let start = size.width - CGFloat(values.count - 1) * step
            var runs: [[CGPoint]] = [[]]
            for (index, value) in values.enumerated() {
                guard let value else {
                    runs.append([])
                    continue
                }
                let y = 0.5 + (size.height - 1) * (1 - min(max(value / top, 0), 1))
                runs[runs.count - 1].append(CGPoint(x: start + CGFloat(index) * step, y: y))
            }
            let line = CGMutablePath()
            let area = CGMutablePath()
            for run in runs where run.count > 1 {
                line.addLines(between: run)
                area.addLines(between: run)
                area.addLine(to: CGPoint(x: run[run.count - 1].x, y: size.height))
                area.addLine(to: CGPoint(x: run[0].x, y: size.height))
                area.closeSubpath()
            }
            return ShapeContents(area: area, line: line)
        }
        .frame(height: theme.graphHeight)
        .accessibilityHidden(true)
    }

    /// One upright bar per reading. Blocks have no gaps, and heights in steps.
    private static func columns(_ values: ArraySlice<Double?>, top: Double, readings: Int, size: CGSize, isBlocky: Bool) -> ShapeContents {
        let step = size.width / CGFloat(readings)
        let block = size.height / max((size.height / 4).rounded(), 1)
        let path = CGMutablePath()
        for (index, value) in values.enumerated() {
            guard let value else { continue }
            let fraction = min(max(value / top, 0), 1)
            // At least a thin line, to tell a zero from a gap.
            let height = isBlocky ? max((size.height * fraction / block).rounded(), 0.25) * block : max(size.height * fraction, 1)
            let x = size.width - CGFloat(values.count - index) * step
            path.addRect(CGRect(x: x, y: size.height - height, width: isBlocky ? step + 0.25 : max(step * 0.55, 1), height: height))
        }
        return ShapeContents(solid: path)
    }
}
