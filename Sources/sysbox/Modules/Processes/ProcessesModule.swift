import SwiftUI

@MainActor
@Observable
final class ProcessesModule: StatModule {
    struct Row: Equatable {
        var name: String
        var value: String
    }

    static let rows = 3
    /// Going through every process is the costliest reading, so it happens less often.
    static let interval: Duration = .seconds(5)

    let id = "processes"
    let title = "top processes"
    let enabledByDefault = false

    private(set) var byCPU: [Row] = []
    private(set) var byMemory: [Row] = []
    private(set) var seconds: Double?

    @ObservationIgnored private let reader = ProcessReader()
    @ObservationIgnored private var last: (samples: [ProcessSample], time: ContinuousClock.Instant)?

    func refresh() {
        let now = ContinuousClock.now
        let elapsed = last.map { $0.time.duration(to: now) }
        // The first result comes early, then every few seconds.
        if let elapsed, seconds != nil, elapsed < Self.interval - .milliseconds(500) { return }
        let samples = reader.samples()
        if let last, let elapsed {
            let period = elapsed / .seconds(1)
            let usages = ProcessUsage.between(last.samples, samples, seconds: period)
            byCPU = ProcessUsage.top(Self.rows, of: usages, by: \.cpu).map { row($0, Format.coreShare($0.cpu)) }
            byMemory = ProcessUsage.top(Self.rows, of: usages, by: \.memory).map { row($0, Format.gigabytes($0.memory)) }
            seconds = usages.isEmpty ? nil : period
        }
        last = (samples, now)
    }

    func reset(missed: Int) {
        last = nil
        seconds = nil
        byCPU = []
        byMemory = []
    }

    private func row(_ usage: ProcessUsage, _ value: String) -> Row {
        Row(name: reader.name(of: usage.pid) ?? "pid \(usage.pid)", value: value)
    }
}

extension ProcessesModule {
    var elements: [StatElement] {
        [
            StatElement("title", .header) { StatHeader(label: "processes", value: "") },
            StatElement("scope", title: "time span") {
                StatRow(label: "yours only", value: self.seconds.map { "last \(Int($0.rounded())) s" } ?? Format.missing)
            },
            StatElement("cpu", .rows(Self.rows + 1), title: "top by cpu") { ProcessRows(title: "by cpu", rows: self.byCPU) },
            StatElement("memory", .rows(Self.rows + 1), title: "top by ram") { ProcessRows(title: "by ram", rows: self.byMemory) },
        ]
    }
}

private struct ProcessRows: View {
    let title: String
    let rows: [ProcessesModule.Row]
    @Environment(\.theme) private var theme

    var body: some View {
        Rows {
            StatRow(label: title, value: "")
            ForEach(0..<ProcessesModule.rows, id: \.self) { index in
                HStack(spacing: 8) {
                    Text(rows.indices.contains(index) ? rows[index].name : Format.missing).truncationMode(.tail)
                    Spacer(minLength: 0)
                    Text(rows.indices.contains(index) ? rows[index].value : "").layoutPriority(1)
                }
                .lineLimit(1)
                .frame(height: theme.rowHeight)
            }
        }
    }
}
