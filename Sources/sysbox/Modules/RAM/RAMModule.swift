import SwiftUI

@MainActor
@Observable
final class RAMModule: StatModule {
    let id = "ram"
    let title = "ram"
    let enabledByDefault = true

    private(set) var used: UInt64?
    private(set) var total: UInt64?
    private(set) var swap: UInt64?
    private(set) var pressure: MemoryPressure?
    private(set) var history = History()

    @ObservationIgnored private let reader = RAMReader()

    var fraction: Double? {
        guard let used, let total, total > 0 else { return nil }
        return Double(used) / Double(total)
    }

    func refresh() {
        used = reader.used()
        total = reader.total()
        swap = reader.swapUsed()
        pressure = reader.pressure()
        history.append(fraction)
    }

    func reset(missed: Int) {
        history.skip(missed)
    }
}

extension RAMModule {
    var elements: [StatElement] {
        [
            StatElement("number", .header) { StatHeader(label: "ram", value: Format.percent(self.fraction)) },
            StatElement("bar", .bar) { ThinBar(fraction: self.fraction) },
            StatElement("graph", .graph) { HistoryGraph(history: self.history) },
            StatElement("used") { StatRow(label: "used", value: Format.gigabytes(self.used)) },
            StatElement("total") { StatRow(label: "total", value: Format.gigabytes(self.total)) },
            StatElement("usedPair", title: "used / total", replaces: ["used", "total"]) {
                PairRow(
                    first: .init(text: Format.gigabytes(self.used), name: "used", widest: "888.8 GB"),
                    second: .init(text: Format.gigabytes(self.total), name: "total", widest: "888.8 GB")
                )
            },
            StatElement("pressure") { StatRow(label: "pressure", value: self.pressure?.label ?? Format.missing) },
            StatElement("swap") { StatRow(label: "swap", value: Format.gigabytes(self.swap)) },
        ]
    }
}
