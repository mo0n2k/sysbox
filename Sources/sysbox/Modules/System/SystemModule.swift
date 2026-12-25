import SwiftUI

@MainActor
@Observable
final class SystemModule: StatModule {
    let id = "system"
    let title = "system"
    let enabledByDefault = false

    private(set) var now: Date?
    private(set) var uptime: Double?

    @ObservationIgnored private let reader = SystemReader()

    func refresh() {
        // Shown in minutes, so it changes and redraws only once a minute.
        let now = Date()
        let minute = Date(timeIntervalSince1970: (now.timeIntervalSince1970 / 60).rounded(.down) * 60)
        if self.now != minute { self.now = minute }
        let uptime = reader.uptime(now: now).map { ($0 / 60).rounded(.down) * 60 }
        if self.uptime != uptime { self.uptime = uptime }
    }

    func reset(missed: Int) {}
}

extension SystemModule {
    var elements: [StatElement] {
        [
            StatElement("title", .header) { StatHeader(label: "system", value: "") },
            StatElement("date") {
                StatRow(
                    label: "date",
                    value: self.now?.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)) ?? Format.missing
                )
            },
            // No seconds, because the panel doesn't refresh every second.
            StatElement("time") {
                StatRow(label: "time", value: self.now?.formatted(date: .omitted, time: .shortened) ?? Format.missing)
            },
            StatElement("uptime") { StatRow(label: "uptime", value: Format.uptime(self.uptime)) },
            StatElement("macos") { StatRow(label: "macos", value: self.reader.version) },
            StatElement("chip") { StatRow(label: "chip", value: self.reader.chip ?? Format.missing) },
        ]
    }
}
