import SwiftUI

@MainActor
@Observable
final class StorageModule: StatModule {
    let id = "storage"
    let title = "storage"
    let enabledByDefault = false

    private(set) var space: StorageSpace?
    private(set) var speed: ByteRates.Speed?

    @ObservationIgnored private lazy var reader = StorageReader()
    @ObservationIgnored private var rates = ByteRates()

    func refresh() {
        space = reader.space()
        speed = rates.update(reader.counters())
    }

    func reset(missed: Int) {
        rates.reset()
        speed = nil
    }
}

extension StorageModule {
    var elements: [StatElement] {
        [
            StatElement("number", .header) { StatHeader(label: "storage", value: Format.percent(self.space?.fraction)) },
            StatElement("bar", .bar) { ThinBar(fraction: self.space?.fraction) },
            StatElement("used") { StatRow(label: "used", value: Format.decimalBytes(self.space.map { Double($0.used) })) },
            StatElement("free") { StatRow(label: "free", value: Format.decimalBytes(self.space.map { Double($0.free) })) },
            StatElement("spacePair", title: "used / free", replaces: ["used", "free"]) {
                PairRow(
                    first: .init(text: Format.shortBytes(self.space.map { Double($0.used) }), name: "used", widest: "88.8 MB"),
                    second: .init(text: Format.shortBytes(self.space.map { Double($0.free) }), name: "free", widest: "88.8 MB")
                )
            },
            StatElement("read") { SpeedRow(label: "read", bytesPerSecond: self.speed?.incoming) },
            StatElement("write") { SpeedRow(label: "write", bytesPerSecond: self.speed?.outgoing) },
            StatElement("speedPair", title: "read / write", replaces: ["read", "write"]) {
                SpeedPairRow(first: (self.speed?.incoming, "read"), second: (self.speed?.outgoing, "write"))
            },
        ]
    }
}
