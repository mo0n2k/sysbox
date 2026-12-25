import SwiftUI

/// The batteries of the Mac and of what is connected to it, as in macOS's Batteries widget.
@MainActor
@Observable
final class DevicesModule: StatModule {
    let id = "devices"
    let title = "devices"
    let enabledByDefault = false

    /// `nil` before the first reading.
    var devices: [DeviceBattery]?

    /// Batteries change slowly.
    @ObservationIgnored private var slow = DevicesModule.makeSlow()
    @ObservationIgnored private let read: () -> [DeviceBattery]

    init(read: @escaping () -> [DeviceBattery] = DevicesModule.readAll) { self.read = read }

    func refresh() {
        let new = slow.get(read: read)
        if new != devices { devices = new }
    }

    /// Reads again right away afterwards.
    func reset(missed: Int) { slow = Self.makeSlow() }

    private static func makeSlow() -> SlowValue<[DeviceBattery]> { SlowValue(lifetime: .seconds(30)) }

    nonisolated static func readAll() -> [DeviceBattery] {
        if let all = PowerSourceList.all() { return DeviceBattery.list(from: all) }
        return DeviceBattery.list(from: PowerSourceList.own()) + [DeviceBattery(label: "accessories", fraction: nil)]
    }
}

extension DevicesModule {
    var elements: [StatElement] {
        [
            StatElement("title", .header) { StatHeader(label: "devices", value: "") },
            StatElement("devices", .meters(4), title: "up to 4 devices") { DeviceRows(devices: self.devices, places: 4) },
            StatElement("moreDevices", .meters(8), title: "up to 8 devices", replaces: ["devices"]) {
                DeviceRows(devices: self.devices, places: 8)
            },
        ]
    }
}

struct DeviceRows: View {
    let devices: [DeviceBattery]?
    let places: Int

    var body: some View {
        Places(items: devices ?? [], count: places, note: devices == nil ? Format.missing : "no devices") { device in
            DeviceRow(device: device)
            ThinBar(fraction: device.fraction, hasRedZone: false)
        }
    }
}

private struct DeviceRow: View {
    let device: DeviceBattery
    @Environment(\.theme) private var theme

    var body: some View {
        StatRow(label: device.label, value: device.value, symbol: device.isCharging ? "bolt.fill" : nil)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(device.label), \(device.value)\(device.isCharging ? ", charging" : "")")
    }
}
