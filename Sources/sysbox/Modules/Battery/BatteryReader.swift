import Foundation
import IOKit.ps

struct BatteryReading: Equatable {
    enum State: String {
        case charging
        case charged
        case onBattery = "on battery"
        /// On the adapter but not charging, for example while macOS holds it at 80%.
        case pluggedIn = "plugged in"
    }

    var fraction: Double?
    var state: State?
    /// To empty or to full, depending on `state`.
    var minutesLeft: Int?
    var health: Double?
    var cycles: Int?

    init() {}

    /// `source` is a description from `IOPSGetPowerSourceDescription`.
    init(source: [String: Any]) {
        if let current = source[kIOPSCurrentCapacityKey] as? Int,
           let full = source[kIOPSMaxCapacityKey] as? Int, full > 0 {
            fraction = Double(current) / Double(full)
        }
        let onAdapter = (source[kIOPSPowerSourceStateKey] as? String).map { $0 == kIOPSACPowerValue }
        if onAdapter == false {
            state = .onBattery
        } else if onAdapter == true {
            if source[kIOPSIsChargingKey] as? Bool == true {
                state = .charging
            } else {
                state = source[kIOPSIsChargedKey] as? Bool == true ? .charged : .pluggedIn
            }
        }
        // -1 means macOS is still working it out, and 0 is only a placeholder.
        let key = switch state {
        case .onBattery: kIOPSTimeToEmptyKey
        case .charging: kIOPSTimeToFullChargeKey
        default: ""
        }
        minutesLeft = (source[key] as? Int).flatMap { $0 > 0 ? $0 : nil }
    }

    /// What a full charge holds now, compared with a new battery.
    static func health(nominal: Int?, design: Int?) -> Double? {
        guard let nominal, let design, nominal > 0, design > 0 else { return nil }
        let health = Double(nominal) / Double(design)
        return health < 1.5 ? min(health, 1) : nil
    }
}

struct BatteryReader {
    private var details = SlowValue<(health: Double?, cycles: Int?)>(lifetime: .seconds(300))

    mutating func read() -> BatteryReading {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as [CFTypeRef]? else { return BatteryReading() }
        let internalBattery = list.lazy
            .compactMap { IOPSGetPowerSourceDescription(info, $0)?.takeUnretainedValue() as? [String: Any] }
            .first { $0[kIOPSTypeKey] as? String == kIOPSInternalBatteryType }
        guard let internalBattery else { return BatteryReading() }
        var reading = BatteryReading(source: internalBattery)
        let slow = details.get {
            (
                BatteryReading.health(
                    nominal: BatteryRegistry.integer("NominalChargeCapacity"),
                    design: BatteryRegistry.integer("DesignCapacity")
                ),
                BatteryRegistry.integer("CycleCount")
            )
        }
        reading.health = slow.health
        reading.cycles = slow.cycles
        return reading
    }
}
