import Foundation
import IOKit

/// All values are in °C.
final class TemperatureReader {
    struct Reading: Equatable {
        var cpu: Double?
        var gpu: Double?
        var battery: Double?
    }

    private let smc = SMC()
    private let keys = Sysctl.string("machdep.cpu.brand_string").flatMap(TemperatureKeys.init)

    func read() -> Reading {
        Reading(
            cpu: Self.average((keys?.cpu ?? []).map { smc?.float($0) }),
            gpu: Self.average((keys?.gpu ?? []).map { smc?.float($0) }),
            battery: battery()
        )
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

    private func battery() -> Double? {
        // macOS 27 moved the value to the battery pack's entry.
        for name in ["AppleSmartBattery", "AppleSmartBatteryPack"] {
            let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching(name))
            guard service != 0 else { continue }
            defer { IOObjectRelease(service) }
            func property(_ key: String) -> Any? {
                IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
            }
            let raw = property("Temperature") as? Int
                ?? (property("BatteryData") as? [String: Any])?["Temperature"] as? Int
            if let celsius = Self.batteryCelsius(raw) { return celsius }
        }
        return nil
    }
}
