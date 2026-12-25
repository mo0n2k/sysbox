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

    var body: some View {
        HStack(spacing: 0) {
            if !hidesNames { Text(label).foregroundStyle(theme.accent) }
            Spacer(minLength: 0)
            Text(value)
        }
        .font(theme.headerFont)
        .lineLimit(1)
        .frame(height: theme.headerHeight)
    }
}

struct StatRow: View {
    let label: String
    let value: String
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 0) {
            Text(label).foregroundStyle(theme.dimText).truncationMode(.tail)
            Spacer(minLength: 8)
            Text(value).layoutPriority(1)
        }
        .lineLimit(1)
        .frame(height: theme.rowHeight)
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
            Text(group.label).foregroundStyle(theme.dimText)
            Spacer(minLength: 0)
            CoreBars(cores: group.cores)
            Text(Format.percent(group.average))
                .frame(width: FontCache.width(of: " 100%", theme.typeface, size: theme.textSize) + 6, alignment: .trailing)
        }
        .frame(height: theme.rowHeight)
    }
}

struct ThinBar: View {
    let fraction: Double?
    @Environment(\.theme) private var theme

    var body: some View {
        ShapeDrawing { size in
            func bar(_ width: CGFloat) -> CGPath {
                let radius = min(width, size.height) / 2
                return CGPath(
                    roundedRect: CGRect(x: 0, y: 0, width: width, height: size.height),
                    cornerWidth: radius, cornerHeight: radius, transform: nil
                )
            }
            return ShapeContents(
                track: bar(size.width),
                solid: fraction.map { bar(size.width * min(max($0, 0), 1)) }
            )
        }
        .frame(height: theme.barHeight)
        .accessibilityHidden(true)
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
            for (index, core) in cores.enumerated() {
                let x = CGFloat(index) * (barWidth + gap)
                track.addRect(CGRect(x: x, y: 0, width: barWidth, height: size.height))
                let height = size.height * min(max(core ?? 0, 0), 1)
                solid.addRect(CGRect(x: x, y: size.height - height, width: barWidth, height: height))
            }
            return ShapeContents(track: track, solid: solid)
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
}
