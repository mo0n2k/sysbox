import Foundation
import Testing
@testable import sysbox

private func states(_ pairs: KeyValuePairs<String, Int64>) -> [StateResidency.State] {
    pairs.map { StateResidency.State(name: $0.key, time: $0.value) }
}

@Suite struct ClockSpeedTests {
    @Test func averageIsWeightedByTimeAndSkipsIdle() throws {
        let clock = try #require(ClockSpeed(
            states: states(["DOWN": 500, "IDLE": 400, "V0P1": 30, "V1P0": 10]), table: [1000, 3000]
        ))
        #expect(clock.megahertz == 1500)
        #expect(clock.activeTime == 40)
        #expect(clock.idleTime == 900)
    }

    @Test func mismatchedTablesGiveNothing() {
        let three = states(["IDLE": 1, "A": 1, "B": 1])
        #expect(ClockSpeed(states: three, table: [1000]) == nil)
        #expect(ClockSpeed(states: three, table: [1, 2, 3]) == nil)
        #expect(ClockSpeed(states: [], table: []) == nil)
        #expect(ClockSpeed(states: states(["IDLE": 1, "A": -5]), table: [1000]) == nil)
    }

    @Test func busyCoresCountForMore() {
        let table = [1000.0, 4000]
        let busy = ClockSpeed(states: states(["IDLE": 0, "A": 0, "B": 90]), table: table)
        let quiet = ClockSpeed(states: states(["IDLE": 80, "A": 10, "B": 0]), table: table)
        let idle = ClockSpeed(states: states(["IDLE": 90, "A": 0, "B": 0]), table: table)
        #expect(ClockSpeed.average([busy, quiet, idle]) == 3700)
        #expect(ClockSpeed.average([idle, idle]) == 0)
        #expect(ClockSpeed.average([busy, nil]) == nil)
        #expect(ClockSpeed.average([]) == nil)
    }
}

@Suite struct FrequencyTableTests {
    private func table(_ speeds: [UInt32]) -> Data {
        speeds.reduce(into: Data()) { data, speed in
            withUnsafeBytes(of: speed.littleEndian) { data.append(contentsOf: $0) }
            data.append(contentsOf: [0x16, 3, 0, 0])
        }
    }

    @Test func kilohertzAndHertzBothBecomeMegahertz() {
        #expect(FrequencyTable.parse(table([912_000, 4_464_000])) == [912, 4464])
        #expect(FrequencyTable.parse(table([600_000_000, 3_204_000_000])) == [600, 3204])
    }

    @Test func offEntryIsDropped() {
        #expect(FrequencyTable.parse(table([0, 338_000_000, 1_470_000_000])) == [338, 1470])
    }

    @Test func orderIsKept() {
        #expect(FrequencyTable.parse(table([952_000_000, 1_056_000_000, 1_053_000_000])) == [952, 1056, 1053])
    }

    @Test func damagedTablesGiveNothing() {
        #expect(FrequencyTable.parse(Data()) == nil)
        #expect(FrequencyTable.parse(Data([1, 2, 3])) == nil)
        #expect(FrequencyTable.parse(table([0, 0])) == nil)
        #expect(FrequencyTable.parse(table([1, 2])) == nil)
    }
}

@Suite struct GPUReadingTests {
    @Test func usageAndSpeed() {
        let reading = GPUReader.reading(states: states(["OFF": 75, "P1": 20, "P2": 5]), table: [400, 1400])
        #expect(reading == GPUReader.Reading(usage: 0.25, megahertz: 600))
    }

    @Test func usageSurvivesAMissingTable() {
        let some = states(["OFF": 75, "P1": 25])
        #expect(GPUReader.reading(states: some, table: nil) == GPUReader.Reading(usage: 0.25, megahertz: nil))
        #expect(GPUReader.reading(states: some, table: [1, 2]) == GPUReader.Reading(usage: 0.25, megahertz: nil))
        #expect(GPUReader.reading(states: [], table: [400]) == GPUReader.Reading())
    }
}

@Suite struct TemperatureTests {
    private let floatInfo: [UInt8] = [4, 0, 0, 0] + "flt ".utf8.reversed()

    @Test func smcFloats() {
        #expect(SMC.decodeFloat(info: floatInfo, value: [0, 0, 0x46, 0x42]) == 49.5)
        #expect(SMC.decodeFloat(info: floatInfo, value: [0, 0]) == nil)
        #expect(SMC.decodeFloat(info: floatInfo, value: [0, 0, 0xC0, 0x7F]) == nil)
        #expect(SMC.decodeFloat(info: [2, 0, 0, 0] + "ui16".utf8.reversed(), value: [0, 0, 0x46, 0x42]) == nil)
        #expect(SMC.decodeFloat(info: [], value: [0, 0, 0x46, 0x42]) == nil)
    }

    @Test func averageLeavesOutImpossibleSensors() {
        #expect(TemperatureReader.average([40, nil, 50, 0, -30, 200]) == 45)
        #expect(TemperatureReader.average([nil, 0]) == nil)
        #expect(TemperatureReader.average([]) == nil)
    }

    @Test func sleepingSensorsAreNotMissingOnes() {
        #expect(TemperatureReader.areAsleep([-4.5, 0.1]))
        #expect(!TemperatureReader.areAsleep([-4.5, 40]))
        #expect(!TemperatureReader.areAsleep([nil, 0.1]))
        #expect(!TemperatureReader.areAsleep([]))
    }

    @Test func battery() {
        #expect(TemperatureReader.batteryCelsius(3319) == 33.19)
        #expect(TemperatureReader.batteryCelsius(0) == nil)
        #expect(TemperatureReader.batteryCelsius(99_999) == nil)
        #expect(TemperatureReader.batteryCelsius(nil) == nil)
    }

    @Test func unknownChipsHaveNoSensors() {
        #expect(TemperatureKeys(chip: "Apple M4")?.gpu.first == "Tg0G")
        #expect(TemperatureKeys(chip: "Apple M4 Pro")?.gpu.first == "Tg1U")
        #expect(TemperatureKeys(chip: "Apple M99") == nil)
        #expect(TemperatureKeys(chip: "") == nil)
    }

    @Test func formatting() {
        #expect(Format.temperature(48.6) == "49°C")
        #expect(Format.temperature(100, unit: .fahrenheit) == "212°F")
        #expect(Format.temperature(-40, unit: .fahrenheit) == "-40°F")
        #expect(Format.temperature(nil) == "n/a")
        #expect(Format.clock(megahertz: 4464) == "4.46 GHz")
        #expect(Format.clock(megahertz: 0) == "idle")
        #expect(Format.clock(megahertz: nil) == "n/a")
    }
}
