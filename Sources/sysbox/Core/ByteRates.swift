/// Turns ever-growing byte counters into speeds.
struct ByteRates {
    struct Counter: Equatable {
        var incoming: UInt64
        var outgoing: UInt64
    }

    struct Speed: Equatable {
        /// Bytes per second.
        var incoming: Double
        var outgoing: Double
    }

    private var last: (counters: [String: Counter], time: ContinuousClock.Instant)?

    /// `nil` until there are two readings. A source that just appeared, or whose
    /// counters went back because it was reset, counts from its next reading.
    mutating func update(_ counters: [String: Counter]?, at time: ContinuousClock.Instant = .now) -> Speed? {
        defer { last = counters.map { ($0, time) } }
        guard let counters, let last else { return nil }
        let seconds = last.time.duration(to: time) / .seconds(1)
        guard seconds > 0 else { return nil }
        var incoming: UInt64 = 0
        var outgoing: UInt64 = 0
        for (name, new) in counters {
            guard let old = last.counters[name], new.incoming >= old.incoming, new.outgoing >= old.outgoing else { continue }
            incoming += new.incoming - old.incoming
            outgoing += new.outgoing - old.outgoing
        }
        return Speed(incoming: Double(incoming) / seconds, outgoing: Double(outgoing) / seconds)
    }

    mutating func reset() { last = nil }
}
