import Foundation
import IOKit.ps
import Testing
@testable import sysbox

@Suite struct ByteRatesTests {
    private let start = ContinuousClock.now
    private func counter(_ incoming: UInt64, _ outgoing: UInt64) -> ByteRates.Counter {
        ByteRates.Counter(incoming: incoming, outgoing: outgoing)
    }

    @Test func speedUsesTheRealTimeBetweenReadings() {
        var rates = ByteRates()
        #expect(rates.update(["en0": counter(1000, 100)], at: start) == nil)
        let speed = rates.update(["en0": counter(6000, 600)], at: start + .seconds(5))
        #expect(speed == ByteRates.Speed(incoming: 1000, outgoing: 100))
    }

    @Test func newAndResetSourcesDoNotSpike() {
        var rates = ByteRates()
        _ = rates.update(["en0": counter(1000, 0), "en1": counter(9_000_000, 0)], at: start)
        let speed = rates.update(
            ["en0": counter(3000, 0), "en1": counter(5, 0), "en5": counter(7_000_000, 0)], at: start + .seconds(2)
        )
        #expect(speed == ByteRates.Speed(incoming: 1000, outgoing: 0))
    }

    @Test func failuresAndResetsGiveNothing() {
        var rates = ByteRates()
        _ = rates.update(["en0": counter(1, 1)], at: start)
        #expect(rates.update(nil, at: start + .seconds(1)) == nil)
        #expect(rates.update(["en0": counter(2, 2)], at: start + .seconds(2)) == nil)
        rates.reset()
        #expect(rates.update(["en0": counter(3, 3)], at: start + .seconds(3)) == nil)
        #expect(rates.update(["en0": counter(4, 4)], at: start + .seconds(3)) == nil)
    }

    @Test func onlyPhysicalInterfacesCount() {
        #expect(["en0", "en12"].allSatisfy(NetworkReader.isCounted))
        #expect(!["lo0", "utun4", "bridge0", "awdl0", "vmenet0", "en", "enx"].contains(where: NetworkReader.isCounted))
    }
}

@Test func slowValuesAreReadAgainAfterTheirLifetime() {
    var value = SlowValue<Int>(lifetime: .seconds(60))
    let start = ContinuousClock.now
    #expect(value.get(at: start) { 1 } == 1)
    #expect(value.get(at: start + .seconds(59)) { 2 } == 1)
    #expect(value.get(at: start + .seconds(60)) { 3 } == 3)
}

@Suite struct BatteryTests {
    private func source(_ power: String, _ more: [String: Any]) -> [String: Any] {
        more.merging([kIOPSCurrentCapacityKey: 56, kIOPSMaxCapacityKey: 100, kIOPSPowerSourceStateKey: power]) { $1 }
    }

    @Test func onBattery() {
        let reading = BatteryReading(source: source(kIOPSBatteryPowerValue, [kIOPSTimeToEmptyKey: 272]))
        #expect(reading.fraction == 0.56)
        #expect(reading.state == .onBattery)
        #expect(reading.minutesLeft == 272)
    }

    @Test func timeIsMissingWhileMacOSCalculates() {
        for minutes in [-1, 0] {
            let reading = BatteryReading(source: source(kIOPSBatteryPowerValue, [kIOPSTimeToEmptyKey: minutes]))
            #expect(reading.minutesLeft == nil)
        }
    }

    @Test func onTheAdapter() {
        let charging = BatteryReading(source: source(
            kIOPSACPowerValue, [kIOPSIsChargingKey: true, kIOPSTimeToFullChargeKey: 45, kIOPSTimeToEmptyKey: 0]
        ))
        #expect(charging.state == .charging)
        #expect(charging.minutesLeft == 45)
        #expect(BatteryReading(source: source(kIOPSACPowerValue, [kIOPSIsChargedKey: true])).state == .charged)
        #expect(BatteryReading(source: source(kIOPSACPowerValue, [:])).state == .pluggedIn)
        #expect(BatteryReading(source: [:]) == BatteryReading())
    }

    @Test func health() {
        #expect(BatteryReading.health(nominal: 5184, design: 5760) == 0.9)
        #expect(BatteryReading.health(nominal: 5800, design: 5760) == 1)
        #expect(BatteryReading.health(nominal: 57600, design: 5760) == nil)
        #expect(BatteryReading.health(nominal: nil, design: 5760) == nil)
        #expect(BatteryReading.health(nominal: 5000, design: 0) == nil)
    }
}

@Suite struct ProcessTests {
    private func sample(_ pid: Int32, _ cpu: Double, _ memory: UInt64 = 0, start: UInt64 = 1) -> ProcessSample {
        ProcessSample(pid: pid, startTime: start, cpuSeconds: cpu, memory: memory)
    }

    @Test func shareIsPerCoreAndNewProcessesAreLeftOut() {
        let old = [sample(1, 10), sample(2, 0), sample(3, 5), sample(9, 1)]
        let new = [sample(1, 20, 7), sample(2, 1, 8), sample(3, 50, start: 2), sample(4, 3)]
        #expect(ProcessUsage.between(old, new, seconds: 5) == [
            ProcessUsage(pid: 1, cpu: 2, memory: 7), ProcessUsage(pid: 2, cpu: 0.2, memory: 8),
        ])
        #expect(ProcessUsage.between(old, new, seconds: 0).isEmpty)
    }

    @Test func topIsSortedAndStable() {
        let usages = [(5, 0.1), (3, 0.9), (4, 0.1), (1, 0.5)].map { ProcessUsage(pid: $0.0, cpu: $0.1, memory: 0) }
        #expect(ProcessUsage.top(3, of: usages, by: \.cpu).map(\.pid) == [3, 1, 4])
    }

    @Test func thisProcessIsMeasured() throws {
        let reader = ProcessReader()
        let pid = ProcessInfo.processInfo.processIdentifier
        let mine = try #require(reader.samples().first { $0.pid == pid })
        let clock = clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID)
        #expect(abs(mine.cpuSeconds - Double(clock) / 1e9) < 0.2)
        #expect(mine.memory > 1_000_000)
        #expect(reader.name(of: pid)?.isEmpty == false)
        #expect(reader.name(of: -1) == nil)
    }
}

@Suite struct PhaseThreeFormatTests {
    @Test func sizesAndSpeeds() {
        #expect(Format.decimalBytes(0) == "0 B")
        #expect(Format.decimalBytes(999) == "999 B")
        #expect(Format.decimalBytes(39_934_171_692) == "39.9 GB")
        #expect(Format.decimalBytes(999_960) == "1.0 MB")
        #expect(Format.decimalBytes(nil) == "n/a")
        #expect(Format.speed(1_250_000) == "1.2 MB/s")
        #expect(Format.speed(1_250_000, unit: .bits) == "10.0 Mbit/s")
        #expect(Format.speed(-1) == "n/a")
    }

    @Test func timesAndPower() {
        #expect(Format.hoursAndMinutes(272) == "4:32")
        #expect(Format.hoursAndMinutes(nil) == "n/a")
        #expect(Format.uptime(59) == "0h 0m")
        #expect(Format.uptime(3 * 86400 + 4 * 3600 + 120) == "3d 4h 2m")
        #expect(Format.uptime(nil) == "n/a")
        #expect(Format.watts(9.06) == "9.1 W")
        #expect(Format.watts(nil) == "n/a")
        #expect(Format.coreShare(1.234) == "123.4%")
        #expect(PowerSensor.plausible(0) == nil)
        #expect(PowerSensor.plausible(9999) == nil)
        #expect(PowerSensor.plausible(9) == 9)
    }

    @Test func storageSpace() {
        #expect(StorageSpace(total: 100, free: 25)?.used == 75)
        #expect(StorageSpace(total: 100, free: 25)?.fraction == 0.75)
        #expect(StorageSpace(total: 100, free: 101) == nil)
        #expect(StorageSpace(total: 0, free: 0) == nil)
        #expect(StorageSpace(total: nil, free: 1) == nil)
    }
}

@Suite struct ColumnLayoutTests {
    @Test func staysInOneColumnWhileItFits() {
        #expect(ColumnLayout.split(heights: [100, 100, 100], spacing: 10, limit: 320) == [[0, 1, 2]])
        #expect(ColumnLayout.split(heights: [], spacing: 10, limit: 320) == [])
    }

    @Test func splitsInOrderIntoBalancedColumns() {
        #expect(ColumnLayout.split(heights: [100, 100, 100], spacing: 10, limit: 319) == [[0, 1], [2]])
        #expect(ColumnLayout.split(heights: [100, 50, 200, 50], spacing: 0, limit: 300) == [[0, 1], [2, 3]])
        #expect(ColumnLayout.split(heights: [200, 200, 200], spacing: 0, limit: 250) == [[0], [1], [2]])
    }

    @Test func aModuleTallerThanTheScreenStillShows() {
        #expect(ColumnLayout.split(heights: [900, 100], spacing: 0, limit: 500) == [[0], [1]])
    }
}

@Test func panelIsBroughtFullyOnScreen() {
    let screen = CGRect(x: 0, y: 50, width: 1000, height: 800)
    func moved(_ x: CGFloat, _ y: CGFloat, height: CGFloat = 300) -> CGPoint {
        PanelPlacement.keepInside(CGRect(x: x, y: y, width: 200, height: height), screen: screen)
    }
    #expect(moved(400, 100) == CGPoint(x: 400, y: 100))
    #expect(moved(-50, 0) == CGPoint(x: 0, y: 50))
    #expect(moved(900, 700) == CGPoint(x: 800, y: 550))
    #expect(moved(400, 100, height: 900) == CGPoint(x: 400, y: -50))
}

@MainActor
@Test func elementsAreUniqueWithinTheirModule() {
    let modules = ModuleRegistry.makeAll()
    #expect(Set(modules.map(\.id)).count == modules.count)
    for module in modules {
        #expect(!module.elements.isEmpty)
        #expect(Set(module.elements.map(\.id)).count == module.elements.count)
    }
    let on = modules.filter(\.enabledByDefault).map(\.id)
    #expect(on == ["cpu", "gpu", "ram", "temperature", "battery", "network"])
}
