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
            StatElement("title", .header) { StatHeader(label: "network", value: "") },
            StatElement("graph", .graph) { HistoryGraph(history: self.history, leastTop: 100_000) },
            StatElement("download") { SpeedRow(label: "download", bytesPerSecond: self.speed?.incoming) },
            StatElement("upload") { SpeedRow(label: "upload", bytesPerSecond: self.speed?.outgoing) },
            StatElement("speedPair", title: "up / down", replaces: ["download", "upload"]) {
                SpeedPairRow(first: (self.speed?.outgoing, "up"), second: (self.speed?.incoming, "down"))
            },
            StatElement("downloaded", title: "total down") {
                StatRow(label: "down since boot", value: Format.decimalBytes(self.total.map { Double($0.incoming) }))
            },
            StatElement("uploaded", title: "total up") {
                StatRow(label: "up since boot", value: Format.decimalBytes(self.total.map { Double($0.outgoing) }))
            },
            StatElement("totalPair", title: "total up / down", replaces: ["downloaded", "uploaded"]) {
                PairRow(
                    label: "total",
                    first: .init(text: Format.shortBytes(self.total.map { Double($0.outgoing) }), name: "up", widest: "88.8 MB"),
                    second: .init(text: Format.shortBytes(self.total.map { Double($0.incoming) }), name: "down", widest: "88.8 MB")
                )
            },
            StatElement("address", title: "local ip") {
                StatRow(label: "local ip", value: self.hidesAddress ? "hidden" : self.address ?? Format.missing)
            },
        ]
    }
}
