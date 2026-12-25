import SwiftUI

@MainActor
@Observable
final class TemperatureModule: StatModule {
    let id = "temperature"
    let title = "temperature"
    let enabledByDefault = true

    private(set) var reading = TemperatureReader.Reading()

    @ObservationIgnored private lazy var reader = TemperatureReader()

    func refresh() { reading = reader.read() }
    func reset(missed: Int) {}
}

extension TemperatureModule {
    var elements: [StatElement] {
        [
            StatElement("title") { StatHeader(label: "temperature", value: "") },
            StatElement("cpu") { StatRow(label: "cpu", value: Format.temperature(self.reading.cpu)) },
            StatElement("gpu") {
                StatRow(label: "gpu", value: self.reading.isGPUAsleep ? "idle" : Format.temperature(self.reading.gpu))
            },
            StatElement("battery") { StatRow(label: "battery", value: Format.temperature(self.reading.battery)) },
        ]
    }
}
