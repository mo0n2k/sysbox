import SwiftUI

@MainActor
@Observable
final class PowerModule: StatModule {
    let id = "power"
    let title = "power"
    let enabledByDefault = false

    private(set) var watts: Double?
    private(set) var history = History()

    @ObservationIgnored private lazy var sensor = PowerSensor()

    /// The graph grows with the power use, but light use stays low.
    var graphTop: Double { max(history.values.lazy.compactMap { $0 }.max() ?? 0, 20) }

    func refresh() {
        watts = sensor.watts()
        history.append(watts)
    }

    func reset(missed: Int) { history.skip(missed) }
}

extension PowerModule {
    var elements: [StatElement] {
        [
            StatElement("title") { StatHeader(label: "power", value: "") },
            StatElement("graph") { HistoryGraph(history: self.history, top: self.graphTop) },
            StatElement("wholeMac") { StatRow(label: "whole mac", value: Format.watts(self.watts)) },
        ]
    }
}
