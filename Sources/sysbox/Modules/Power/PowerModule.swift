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

    func refresh() {
        watts = sensor.watts()
        history.append(watts)
    }

    func reset(missed: Int) { history.skip(missed) }
}

extension PowerModule {
    var elements: [StatElement] {
        [
            StatElement("title", .header) { StatHeader(label: "power", value: "") },
            StatElement("graph", .graph) { HistoryGraph(history: self.history, leastTop: 20) },
            StatElement("wholeMac") { StatRow(label: "whole mac", value: Format.watts(self.watts)) },
        ]
    }
}
