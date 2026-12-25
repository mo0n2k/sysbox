import SwiftUI

@MainActor
@Observable
final class CPUModule: StatModule {
    let id = "cpu"
    let title = "cpu"
    let enabledByDefault = true

    private(set) var usage: CPUUsage?
    private(set) var groups: [CoreGroup]
    private(set) var load: [Double]?
    private(set) var clocks: CPUClockReader.Clocks?
    private(set) var history = History()

    @ObservationIgnored private let reader = CPUReader()
    @ObservationIgnored private lazy var clockReader = CPUClockReader()
    @ObservationIgnored private let kinds: [Int: CoreKind]
    @ObservationIgnored private let noCores: [Double?]
    @ObservationIgnored private var lastTicks: [CoreTicks]?
    /// Clock speeds need a sample of their own, the costliest reading of all.
    @ObservationIgnored private var readsClocks = true

    init() {
        kinds = reader.coreKinds()
        // Lay out every core from the start, so the panel doesn't resize on the first reading.
        noCores = Array(repeating: nil, count: ProcessInfo.processInfo.processorCount)
        groups = CoreGroup.make(cores: noCores, kinds: kinds)
    }

    func refresh() {
        let ticks = reader.ticks()
        if let lastTicks {
            usage = ticks.flatMap { CPUUsage(from: lastTicks, to: $0) }
            history.append(usage?.total)
        }
        lastTicks = ticks
        groups = CoreGroup.make(cores: usage?.cores ?? noCores, kinds: kinds)
        load = reader.loadAverage()
        if readsClocks { clocks = clockReader.read() }
    }

    func use(_ elements: Set<String>) {
        let needed = !elements.isDisjoint(with: ["performanceClock", "efficiencyClock", "clockPair"])
        guard needed != readsClocks else { return }
        readsClocks = needed
        clocks = nil
        clockReader.reset()
    }

    func reset(missed: Int) {
        lastTicks = nil
        clockReader.reset()
        clocks = nil
        usage = nil
        history.skip(missed)
    }
}

extension CPUModule {
    var elements: [StatElement] {
        [
            StatElement("number", .header) { StatHeader(label: "cpu", value: Format.percent(self.usage?.total)) },
            StatElement("bar", .bar) { ThinBar(fraction: self.usage?.total) },
            StatElement("graph", .graph) { HistoryGraph(history: self.history) },
            StatElement("cores", .rows(self.groups.count)) {
                Rows { ForEach(self.groups, id: \.label) { CoreGroupRow(group: $0) } }
            },
            StatElement("performanceClock") { StatRow(label: "performance clock", value: Format.clock(megahertz: self.clocks?.performance)) },
            StatElement("efficiencyClock") { StatRow(label: "efficiency clock", value: Format.clock(megahertz: self.clocks?.efficiency)) },
            StatElement("clockPair", title: "both clocks", replaces: ["performanceClock", "efficiencyClock"]) {
                PairRow(
                    first: .init(text: Format.clock(megahertz: self.clocks?.performance), name: "perf", widest: "8.88 GHz"),
                    second: .init(text: Format.clock(megahertz: self.clocks?.efficiency), name: "eff", widest: "8.88 GHz")
                )
            },
            StatElement("load") {
                StatRow(
                    label: "load",
                    value: (0..<3).map { Format.load(self.load?[$0]) }.joined(separator: "  ")
                )
            },
        ]
    }
}
