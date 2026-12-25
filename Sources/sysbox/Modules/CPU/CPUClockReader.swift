/// Average speed of each kind of core between two readings.
final class CPUClockReader {
    struct Clocks: Equatable {
        var performance: Double?
        var efficiency: Double?
    }

    private let report = IOReportReader(group: "CPU Stats", subgroup: "CPU Core Performance States")
    private let performance = FrequencyTable.performance.read()
    private let efficiency = FrequencyTable.efficiency.read()

    func read() -> Clocks? {
        guard let cores = report?.read() else { return nil }
        func average(_ kind: String, _ table: [Double]?) -> Double? {
            guard let table else { return nil }
            return ClockSpeed.average(
                cores.filter { $0.channel.contains(kind) }.map { ClockSpeed(states: $0.states, table: table) }
            )
        }
        return Clocks(performance: average("PCPU", performance), efficiency: average("ECPU", efficiency))
    }

    func reset() { report?.reset() }
}
