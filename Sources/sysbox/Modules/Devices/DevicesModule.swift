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

/// Always has room for the same number of devices, so the panel doesn't jump when one connects.
struct DeviceRows: View {
    let devices: [DeviceBattery]?
    let places: Int
    @Environment(\.theme) private var theme

    /// The devices with a place of their own, and how many are left out.
    nonisolated static func fit(_ devices: [DeviceBattery], places: Int) -> (shown: ArraySlice<DeviceBattery>, hidden: Int) {
        guard devices.count > places else { return (devices[...], 0) }
        return (devices.prefix(places - 1), devices.count - places + 1)
    }

    var body: some View {
        let (shown, hidden) = Self.fit(devices ?? [], places: places)
        VStack(spacing: theme.rowSpacing) {
            ForEach(0..<places, id: \.self) { place in
                VStack(spacing: theme.meterSpacing) {
                    if place < shown.count {
                        DeviceRow(device: shown[place])
                        ThinBar(fraction: shown[place].fraction, hasRedZone: false)
                    } else {
                        let note = place > 0 ? (hidden > 0 && place == shown.count ? "+\(hidden) more" : "") : devices == nil ? Format.missing : "no devices"
                        StatRow(label: note, value: "")
                        Color.clear.frame(height: theme.barHeight)
                    }
                }
            }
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
