/// Average speed over the time spent running. Idle time doesn't count.
struct ClockSpeed: Equatable {
    /// The names of states in which nothing runs.
    static let idleStates: Set = ["IDLE", "DOWN", "OFF"]

    private(set) var activeTime: Double = 0
    private(set) var idleTime: Double = 0
    private var weighted: Double = 0

    /// `table` holds the MHz of each running state, in order. `nil` if they don't match up.
    init?(states: [StateResidency.State], table: [Double]) {
        let running = states.filter { !Self.idleStates.contains($0.name) }
        guard !running.isEmpty, running.count == table.count, states.allSatisfy({ $0.time >= 0 }) else { return nil }
        for (state, mhz) in zip(running, table) {
            activeTime += Double(state.time)
            weighted += Double(state.time) * mhz
        }
        idleTime = states.reduce(0) { $0 + Double($1.time) } - activeTime
    }

    /// 0 if nothing ran.
    var megahertz: Double { activeTime > 0 ? weighted / activeTime : 0 }

    /// Combines cores of one cluster, so busy cores count for more.
    static func average(_ clocks: [ClockSpeed?]) -> Double? {
        let known = clocks.compactMap { $0 }
        guard !known.isEmpty, known.count == clocks.count else { return nil }
        let active = known.reduce(0) { $0 + $1.activeTime }
        return active > 0 ? known.reduce(0) { $0 + $1.weighted } / active : 0
    }
}
