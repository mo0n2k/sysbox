/// The whole Mac's power use, from the undocumented SMC sensor PSTR. It is
/// measured directly, so it has none of the frozen counters and catch-up spikes
/// of macOS 27's energy counters. Found through macmon; see THIRD_PARTY.md.
final class PowerSensor {
    private let smc = SMC()

    func watts() -> Double? { Self.plausible(smc?.float("PSTR")) }

    /// A running Mac always uses some power, and no Apple silicon Mac uses 500 W.
    static func plausible(_ watts: Double?) -> Double? {
        watts.flatMap { $0 > 0.05 && $0 < 500 ? $0 : nil }
    }
}
