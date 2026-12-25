import SwiftUI
import Testing
@testable import sysbox

/// Made-up entries, shaped like those in macOS's list.
@Suite struct DeviceBatteryTests {
    private let mac: [String: Any] = [
        "Type": "InternalBattery", "Name": "secret", "Current Capacity": 60, "Max Capacity": 100, "Is Present": true, "Is Charging": true,
        "Power Source State": "AC Power",
    ]

    private func accessory(_ category: String, _ level: Int?, id: String = "a", _ more: [String: Any] = [:]) -> [String: Any] {
        var source: [String: Any] = [
            "Type": "Accessory Source", "Accessory Category": category, "Name": "secret", "Accessory Identifier": id, "Max Capacity": 100,
            "Is Present": true, "Is Charging": false, "Power Source State": "Battery Power", "Vendor ID": 76,
        ]
        source["Current Capacity"] = level
        return source.merging(more) { $1 }
    }

    private func airPods(_ left: Int?, _ right: Int?, charging: (Bool, Bool) = (false, false), product: Int = 0x2014) -> [String: Any] {
        accessory("Headset", min(left ?? 100, right ?? 100), [
            "Product ID": product, "Part Identifier": "Combined",
            "Combined Parts": [
                accessory("Headset", left, ["Part Identifier": "Left", "Is Charging": charging.0]),
                accessory("Headset", right, ["Part Identifier": "Right", "Is Charging": charging.1]),
            ],
        ])
    }

    @Test func theMacComesFirstThenAirPodsAndWatch() {
        let sources = [
            accessory("Mouse", 40), accessory("Watch", 71), accessory("Audio Battery Case", 55, ["Product ID": 0x2014]), mac, airPods(100, 100),
        ]
        let expected = [
            DeviceBattery(label: "macbook", fraction: 0.6, isCharging: true), DeviceBattery(label: "airpods", fraction: 1),
            DeviceBattery(label: "airpods case", fraction: 0.55), DeviceBattery(label: "watch", fraction: 0.71),
            DeviceBattery(label: "mouse", fraction: 0.4),
        ]
        #expect(DeviceBattery.list(from: sources) == expected)
        #expect(DeviceBattery.list(from: sources.reversed()) == expected)
    }

    @Test func earbudsShareARowAndShowBothWhenTheyDiffer() {
        func device(_ source: [String: Any]) -> DeviceBattery { DeviceBattery.list(from: [source])[0] }
        #expect(device(airPods(90, 90)).value == "90%")
        #expect(device(airPods(80, 75)).value == "L 80% R 75%")
        #expect(device(airPods(80, 75)).fraction == 0.75)
        #expect(device(airPods(nil, 75)).value == "L n/a R 75%")
        #expect(device(airPods(nil, nil)).value == "n/a")
        #expect(!device(airPods(80, 75, charging: (true, false))).isCharging)
        #expect(device(airPods(80, 75, charging: (true, true))).isCharging)
        #expect(device(accessory("Headset", 50, ["Product ID": 0x2014, "Part Identifier": "Left"])).label == "airpods left")
    }

    @Test func onlyKnownAirPodsAreCalledThat() {
        let labels = DeviceBattery.list(from: [
            airPods(50, 50, product: 0x1234), accessory("Headphone", 50, ["Vendor ID": 9]), accessory("Audio Battery Case", 50, ["Vendor ID": 9]),
        ]).map(\.label)
        #expect(Set(labels) == ["headphones", "earbuds", "earbuds case"])
    }

    @Test func otherTypesShowUpByThemselvesWithoutTheirNames() {
        let devices = DeviceBattery.list(from: [
            accessory("Keyboard", 10), accessory("Trackpad", 20), accessory("Mouse", 30, id: "b"), accessory("Mouse", 31, id: "a"),
            accessory("Game Controller", 40), accessory("Something New", 50), accessory("Weird: 1.2.3!", 60),
        ])
        #expect(Set(devices.map(\.label)) == ["keyboard", "trackpad", "mouse", "mouse 2", "controller", "something new", "device"])
        #expect(devices.first { $0.label == "mouse" }?.fraction == 0.31)
        #expect(!devices.contains { "\($0)".contains("secret") })
    }

    @Test func awayDevicesAreLeftOutAndUnreadableOnesHaveNoNumber() {
        let away = [accessory("Watch", 50, ["Power Source State": "Off Line"]), accessory("Mouse", 50, ["Is Present": false])]
        #expect(DeviceBattery.list(from: away).isEmpty)
        for bad in [accessory("Watch", nil), accessory("Watch", 101), accessory("Watch", -1), accessory("Watch", 0, ["Max Capacity": 0])] {
            #expect(DeviceBattery.list(from: [bad]) == [DeviceBattery(label: "watch", fraction: nil)])
        }
        #expect(DeviceBattery.list(from: [[:]]) == [DeviceBattery(label: "device", fraction: nil)])
        #expect(DeviceBattery.list(from: []).isEmpty)
    }

    @Test func moreDevicesThanPlacesAreCounted() {
        let devices = (1...6).map { DeviceBattery(label: "\($0)", fraction: 1) }
        #expect(PlaceList<DeviceBattery, EmptyView>.fit(devices, count: 4).shown.map(\.label) == ["1", "2", "3"])
        #expect(PlaceList<DeviceBattery, EmptyView>.fit(devices, count: 4).hidden == 3)
        #expect(PlaceList<DeviceBattery, EmptyView>.fit(devices, count: 6).hidden == 0)
        #expect(PlaceList<DeviceBattery, EmptyView>.fit([], count: 4).shown.isEmpty)
    }
}

@MainActor
@Suite struct DevicesModuleTests {
    @Test func readsSeldomAndAgainAfterAPause() {
        var reads = 0
        let module = DevicesModule { reads += 1; return [] }
        for _ in 0..<10 { module.refresh() }
        #expect(reads == 1)
        module.reset(missed: 3)
        module.refresh()
        #expect(reads == 2)
    }

    @Test func isOffAfterAnUpdateAndLeavesTheLayoutAlone() {
        let old = ["cpu", "gpu", "ram", "temperature", "battery", "network", "storage", "power", "system", "processes"]
        let store = MemoryStore(["panel.layout.v1": ["order": Array(old.reversed()), "shown": [:], "hidden": [:]] as [String: Any]])
        let setup = Settings(store: store).setup(for: ModuleRegistry.makeAll())
        #expect(setup["devices"]?.isOn == false)
        #expect(setup.modules.map(\.id).filter { $0 != "devices" } == old.reversed())
        #expect(setup["devices"]?.shown == ["title", "devices"])
    }

    @Test func thisMacsListCanBeRead() throws {
        let all = try #require(PowerSourceList.all())
        #expect(all.count >= PowerSourceList.own().count)
        #expect(DevicesModule.readAll().allSatisfy { !$0.label.isEmpty && (0...1).contains($0.fraction ?? 0) })
    }

    /// The height is the same for any number of devices, in every theme and layout.
    @Test func connectingDevicesNeverChangesTheSize() {
        let long = DeviceBattery(label: "airpods", fraction: 1, isCharging: true, sides: .init(left: 1, right: 0.99))
        for theme in NamedTheme.builtIn.map(\.theme) + [Theme(textSize: 18, spacing: 1.6, width: 0.85), Theme(textSize: 9, spacing: 0.5)] {
            for (places, count) in [(4, 0), (4, 1), (4, 4), (4, 9), (8, 3), (8, 12)] {
                let view = NSHostingView(rootView: DeviceRows(devices: Array(repeating: long, count: count), places: places)
                    .frame(width: theme.columnWidth).font(theme.font).environment(\.theme, theme))
                #expect(view.fittingSize == CGSize(width: theme.columnWidth, height: StatElement.Kind.meters(places).height(theme)))
            }
        }
    }
}
