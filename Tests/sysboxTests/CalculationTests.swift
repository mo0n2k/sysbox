import Testing
@testable import sysbox

@Suite struct CPUUsageTests {
    let zero = CoreTicks(user: 0, system: 0, idle: 0, nice: 0)

    @Test func usageIsBusyTimeOverAllTime() throws {
        let new = [
            CoreTicks(user: 30, system: 15, idle: 50, nice: 5),
            CoreTicks(user: 0, system: 0, idle: 100, nice: 0),
        ]
        let usage = try #require(CPUUsage(from: [zero, zero], to: new))
        #expect(usage.cores == [0.5, 0])
        #expect(usage.total == 0.25)
    }

    @Test func countersMayWrapAround() throws {
        let old = [CoreTicks(user: .max - 9, system: 0, idle: 0, nice: 0)]
        let new = [CoreTicks(user: 15, system: 0, idle: 75, nice: 0)]
        let usage = try #require(CPUUsage(from: old, to: new))
        #expect(usage.total == 0.25)
    }

    @Test func incomparableReadingsGiveNothing() {
        #expect(CPUUsage(from: [], to: []) == nil)
        #expect(CPUUsage(from: [zero], to: [zero, zero]) == nil)
        #expect(CPUUsage(from: [zero], to: [zero]) == nil)
    }

    @Test func stalledCoreIsMissingNotZero() throws {
        let moved = CoreTicks(user: 1, system: 0, idle: 1, nice: 0)
        let usage = try #require(CPUUsage(from: [zero, zero], to: [moved, zero]))
        #expect(usage.cores == [0.5, nil])
        #expect(usage.total == 0.5)
    }

    @Test func coresAreGroupedByKind() {
        let groups = CoreGroup.make(
            cores: [0.1, 0.8, 0.3, nil],
            kinds: [0: .efficiency, 1: .performance, 2: .efficiency, 3: .performance]
        )
        #expect(groups == [
            CoreGroup(label: "performance", cores: [0.8, nil]),
            CoreGroup(label: "efficiency", cores: [0.1, 0.3]),
        ])
        #expect(groups[0].average == 0.8)
        #expect(CoreGroup(label: "", cores: [nil]).average == nil)
    }

    @Test func unknownKindsAreNotGuessed() {
        let groups = CoreGroup.make(cores: [0.1, 0.2], kinds: [0: .efficiency])
        #expect(groups == [CoreGroup(label: "cores", cores: [0.1, 0.2])])
    }
}

@Suite struct RAMUsageTests {
    @Test func usedIsAppPlusWiredPlusCompressed() {
        let pages = MemoryPages(anonymous: 100, purgeable: 10, wired: 20, compressor: 5)
        #expect(pages.usedBytes(pageSize: 16384) == 115 * 16384)
    }

    @Test func purgeableAboveAnonymousDoesNotUnderflow() {
        let pages = MemoryPages(anonymous: 1, purgeable: 2, wired: 3, compressor: 0)
        #expect(pages.usedBytes(pageSize: 1) == 3)
    }

    @Test func onlyKnownPressureLevelsAreShown() {
        #expect(MemoryPressure(rawValue: 1) == .normal)
        #expect(MemoryPressure(rawValue: 2) == .warning)
        #expect(MemoryPressure(rawValue: 4) == .critical)
        #expect(MemoryPressure(rawValue: 3) == nil)
    }
}

@Suite struct FormatTests {
    @Test func percent() {
        #expect(Format.percent(0) == "0%")
        #expect(Format.percent(0.426) == "43%")
        #expect(Format.percent(1.2) == "100%")
        #expect(Format.percent(nil) == "n/a")
        #expect(Format.percent(.nan) == "n/a")
    }

    @Test func gigabytes() {
        #expect(Format.gigabytes(17_179_869_184) == "16.0 GB")
        #expect(Format.gigabytes(457_179_136) == "0.4 GB")
        #expect(Format.gigabytes(0) == "0.0 GB")
        #expect(Format.gigabytes(nil) == "n/a")
    }

    @Test func load() {
        #expect(Format.load(2.567) == "2.57")
        #expect(Format.load(nil) == "n/a")
    }
}

@Test func historyKeepsTheNewestValuesAndGaps() {
    var history = History(capacity: 3)
    [0.1, 0.2, nil, 0.4].forEach { history.append($0) }
    #expect(history.values == [0.2, nil, 0.4])
    history.skip(2)
    #expect(history.values == [0.4, nil, nil])
    history.skip(1_000)
    #expect(history.values == [nil, nil, nil])
}
