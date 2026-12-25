import Foundation
import IOKit

/// Undocumented battery details from the I/O Registry.
enum BatteryRegistry {
    /// macOS 27 moved several values into a "BatteryData" dictionary, and some of
    /// those to the battery pack's own entry.
    static func integer(_ key: String) -> Int? {
        for name in ["AppleSmartBattery", "AppleSmartBatteryPack"] {
            let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching(name))
            guard service != 0 else { continue }
            defer { IOObjectRelease(service) }
            func property(_ key: String) -> Any? {
                IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
            }
            // Negative currents are stored as huge unsigned numbers, which int64Value undoes.
            let value = property(key) as? NSNumber ?? (property("BatteryData") as? [String: Any])?[key] as? NSNumber
            if let value { return Int(value.int64Value) }
        }
        return nil
    }
}
