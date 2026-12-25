import SwiftUI

@MainActor
@Observable
final class BatteryModule: StatModule {
    let id = "battery"
    let title = "battery"
    let enabledByDefault = true

    var reading = BatteryReading()

    @ObservationIgnored private var reader = BatteryReader()

    func refresh() { reading = reader.read() }
    func reset(missed: Int) {}
}

extension BatteryModule {
    var elements: [StatElement] {
        [
            StatElement("number", .header) { StatHeader(label: "battery", value: Format.percent(self.reading.fraction)) },
            StatElement("bar", .bar) { ThinBar(fraction: self.reading.fraction, hasRedZone: false) },
            StatElement("state") { StatRow(label: "state", value: self.reading.state?.rawValue ?? Format.missing) },
            StatElement("timeLeft") {
                StatRow(
                    label: self.reading.state == .charging ? "until full" : "time left",
                    value: Format.hoursAndMinutes(self.reading.minutesLeft)
                )
            },
            StatElement("health") { StatRow(label: "health", value: Format.percent(self.reading.health)) },
            StatElement("cycles") { StatRow(label: "cycles", value: self.reading.cycles.map(String.init) ?? Format.missing) },
        ]
    }
}
