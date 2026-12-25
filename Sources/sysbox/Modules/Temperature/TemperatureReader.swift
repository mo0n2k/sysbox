import Foundation

/// All values are in °C.
final class TemperatureReader {
    struct Reading: Equatable {
        var cpu: Double?
        var gpu: Double?
        /// The GPU is switched off to save power, and its sensors with it.
        var isGPUAsleep = false
        var battery: Double?
    }

    private let smc = SMC()
    /// The battery reports only about once a minute, and is slower to read.
    private var battery = SlowValue<Int?>(lifetime: .seconds(20))
    private let keys = Sysctl.string("machdep.cpu.brand_string").flatMap(TemperatureKeys.init)

    func read() -> Reading {
        let gpu = (keys?.gpu ?? []).map { smc?.float($0) }
        return Reading(
            cpu: Self.average((keys?.cpu ?? []).map { smc?.float($0) }),
            gpu: Self.average(gpu),
            isGPUAsleep: Self.areAsleep(gpu),
            battery: Self.batteryCelsius(battery.get { BatteryRegistry.integer("Temperature") })
        )
    }

    /// Sensors without power answer with values around or below 0, about -4.5 and 0.1 on an M4.
    static func areAsleep(_ sensors: [Double?]) -> Bool {
        !sensors.isEmpty && sensors.allSatisfy { ($0 ?? .infinity) < 5 }
    }

    /// Sensors that are missing, or report something no running chip could be, are left out.
    static func average(_ sensors: [Double?]) -> Double? {
        let usable = sensors.compactMap { $0 }.filter { (5...125).contains($0) }
        return usable.isEmpty ? nil : usable.reduce(0, +) / Double(usable.count)
    }

    /// The registry holds hundredths of a degree.
    static func batteryCelsius(_ raw: Int?) -> Double? {
        raw.map { Double($0) / 100 }.flatMap { (-20...100).contains($0) && $0 != 0 ? $0 : nil }
    }
}
