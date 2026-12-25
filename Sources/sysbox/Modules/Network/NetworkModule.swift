import SwiftUI

@MainActor
@Observable
final class NetworkModule: StatModule {
    let id = "network"
    let title = "network"
    let enabledByDefault = true

    private(set) var speed: ByteRates.Speed?
    private(set) var total: ByteRates.Counter?
    private(set) var address: String?
    private(set) var history = History()
    /// For screenshots.
    var hidesAddress = false

    @ObservationIgnored private let reader = NetworkReader()
    @ObservationIgnored private var rates = ByteRates()

    /// The graph grows with the traffic, but quiet traffic stays low.
    var graphTop: Double { max(history.values.lazy.compactMap { $0 }.max() ?? 0, 100_000) }

    func refresh() {
        let isFirst = speed == nil
        let counters = reader.counters()
        speed = rates.update(counters)
        if speed != nil || !isFirst { history.append(speed.map { $0.incoming + $0.outgoing }) }
        total = counters.map {
            $0.values.reduce(into: ByteRates.Counter(incoming: 0, outgoing: 0)) {
                $0.incoming += $1.incoming
                $0.outgoing += $1.outgoing
            }
        }
        address = reader.localAddress()
    }

    func reset(missed: Int) {
        rates.reset()
        speed = nil
        history.skip(missed)
    }
}

extension NetworkModule {
    var elements: [StatElement] {
        [
            StatElement("title") { StatHeader(label: "network", value: "") },
            StatElement("graph") { HistoryGraph(history: self.history, top: self.graphTop) },
            StatElement("download") { StatRow(label: "download", value: Format.speed(self.speed?.incoming)) },
            StatElement("upload") { StatRow(label: "upload", value: Format.speed(self.speed?.outgoing)) },
            StatElement("downloaded") {
                StatRow(label: "down since boot", value: Format.decimalBytes(self.total.map { Double($0.incoming) }))
            },
            StatElement("uploaded") {
                StatRow(label: "up since boot", value: Format.decimalBytes(self.total.map { Double($0.outgoing) }))
            },
            StatElement("address") {
                StatRow(label: "local ip", value: self.hidesAddress ? "hidden" : self.address ?? Format.missing)
            },
        ]
    }
}
