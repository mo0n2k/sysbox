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
            StatElement("number") { StatHeader(label: "storage", value: Format.percent(self.space?.fraction)) },
            StatElement("bar") { ThinBar(fraction: self.space?.fraction) },
            StatElement("used") { StatRow(label: "used", value: Format.decimalBytes(self.space.map { Double($0.used) })) },
            StatElement("free") { StatRow(label: "free", value: Format.decimalBytes(self.space.map { Double($0.free) })) },
            StatElement("read") { StatRow(label: "read", value: Format.speed(self.speed?.incoming)) },
            StatElement("write") { StatRow(label: "write", value: Format.speed(self.speed?.outgoing)) },
        ]
    }
}
