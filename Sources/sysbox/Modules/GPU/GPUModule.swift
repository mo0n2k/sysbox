import SwiftUI

@MainActor
@Observable
final class GPUModule: StatModule {
    let id = "gpu"
    let title = "gpu"
    let enabledByDefault = true

    private(set) var reading: GPUReader.Reading?
    private(set) var history = History()

    @ObservationIgnored private lazy var reader = GPUReader()
    @ObservationIgnored private var isFirst = true

    func refresh() {
        reading = reader.read()
        if !isFirst { history.append(reading?.usage) }
        isFirst = false
    }

    func reset(missed: Int) {
        reader.reset()
        reading = nil
        history.skip(missed)
        isFirst = true
    }
}

extension GPUModule {
    var elements: [StatElement] {
        [
            StatElement("number", .header) { StatHeader(label: "gpu", value: Format.percent(self.reading?.usage)) },
            StatElement("bar", .bar) { ThinBar(fraction: self.reading?.usage) },
            StatElement("graph", .graph) { HistoryGraph(history: self.history) },
            StatElement("clock") { StatRow(label: "clock", value: Format.clock(megahertz: self.reading?.megahertz)) },
        ]
    }
}
