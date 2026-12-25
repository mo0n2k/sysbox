/// GPU use and speed, averaged between two readings.
final class GPUReader {
    struct Reading: Equatable {
        /// Share of the time the GPU was running, 0...1.
        var usage: Double?
        var megahertz: Double?
    }

    private let report = IOReportReader(group: "GPU Stats", subgroup: "GPU Performance States")
    private let table = FrequencyTable.gpu.read()

    func read() -> Reading? {
        guard let states = report?.read()?.first(where: { $0.channel == "GPUPH" })?.states else { return nil }
        return Self.reading(states: states, table: table)
    }

    static func reading(states: [StateResidency.State], table: [Double]?) -> Reading {
        let all = states.reduce(0) { $0 + Double($1.time) }
        let idle = states.filter { ClockSpeed.idleStates.contains($0.name) }.reduce(0) { $0 + Double($1.time) }
        let valid = all > 0 && states.allSatisfy { $0.time >= 0 }
        return Reading(
            usage: valid ? (all - idle) / all : nil,
            megahertz: valid ? table.flatMap { ClockSpeed(states: states, table: $0)?.megahertz } : nil
        )
    }

    func reset() { report?.reset() }
}
