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
            StatElement("cpu") { TemperatureRow(label: "cpu", celsius: self.reading.cpu) },
            StatElement("gpu") {
                TemperatureRow(label: "gpu", celsius: self.reading.gpu, isIdle: self.reading.isGPUAsleep)
            },
            StatElement("battery") { TemperatureRow(label: "battery", celsius: self.reading.battery) },
        ]
    }
}
