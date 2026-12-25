import SwiftUI

// Every piece has a fixed height and values are right-aligned in a fixed-width
// panel, so changing numbers never move anything else.

struct StatHeader: View {
    let label: String
    let value: String

    var body: some View {
        HStack(spacing: 0) {
            Text(label).foregroundStyle(Theme.accent)
            Spacer(minLength: 0)
            Text(value)
        }
        .font(Theme.headerFont)
        .lineLimit(1)
        .frame(height: 16)
    }
}

struct StatRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(spacing: 0) {
            Text(label).foregroundStyle(Theme.dimText)
            Spacer(minLength: 0)
            Text(value)
        }
        .lineLimit(1)
        .frame(height: Theme.rowHeight)
    }
}

struct ThinBar: View {
    let fraction: Double?

    var body: some View {
        Canvas { context, size in
            let track = CGRect(origin: .zero, size: size)
            context.fill(Path(roundedRect: track, cornerRadius: size.height / 2), with: .color(Theme.track))
            guard let fraction else { return }
            let width = size.width * min(max(fraction, 0), 1)
            let fill = CGRect(x: 0, y: 0, width: width, height: size.height)
            context.fill(Path(roundedRect: fill, cornerRadius: size.height / 2), with: .color(Theme.accent))
        }
        .frame(height: 3)
        .accessibilityHidden(true)
    }
}

/// One small upright bar per core.
struct CoreBars: View {
    let cores: [Double?]
    private let barWidth: CGFloat = 5
    private let gap: CGFloat = 4

    var body: some View {
        Canvas { context, size in
            for (index, core) in cores.enumerated() {
                let x = CGFloat(index) * (barWidth + gap)
                let track = CGRect(x: x, y: 0, width: barWidth, height: size.height)
                context.fill(Path(roundedRect: track, cornerRadius: 1), with: .color(Theme.track))
                guard let core else { continue }
                let height = size.height * min(max(core, 0), 1)
                let fill = CGRect(x: x, y: size.height - height, width: barWidth, height: height)
                context.fill(Path(roundedRect: fill, cornerRadius: 1), with: .color(Theme.accent))
            }
        }
        .frame(width: CGFloat(cores.count) * (barWidth + gap) - gap, height: 12)
        .accessibilityHidden(true)
    }
}

/// A 0...1 line graph. The newest reading is on the right; gaps stay empty.
struct HistoryGraph: View {
    let history: History

    var body: some View {
        Canvas { context, size in
            let step = size.width / CGFloat(max(history.capacity - 1, 1))
            let start = size.width - CGFloat(history.values.count - 1) * step
            var runs: [[CGPoint]] = [[]]
            for (index, value) in history.values.enumerated() {
                guard let value else {
                    runs.append([])
                    continue
                }
                let y = 0.5 + (size.height - 1) * (1 - min(max(value, 0), 1))
                runs[runs.count - 1].append(CGPoint(x: start + CGFloat(index) * step, y: y))
            }
            for run in runs where run.count > 1 {
                var line = Path()
                line.addLines(run)
                var area = line
                area.addLine(to: CGPoint(x: run[run.count - 1].x, y: size.height))
                area.addLine(to: CGPoint(x: run[0].x, y: size.height))
                area.closeSubpath()
                context.fill(area, with: .color(Theme.accent.opacity(0.14)))
                context.stroke(line, with: .color(Theme.accent.opacity(0.85)), lineWidth: 1)
            }
        }
        .frame(height: 28)
        .accessibilityHidden(true)
    }
}
