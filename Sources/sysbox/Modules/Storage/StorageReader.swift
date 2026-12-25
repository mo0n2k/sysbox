import Foundation
import IOKit

struct StorageSpace: Equatable {
    var total: Int64
    /// Includes space macOS can clear when it is needed, as in Finder.
    var free: Int64

    var used: Int64 { total - free }
    var fraction: Double { Double(used) / Double(total) }

    init?(total: Int64?, free: Int64?) {
        guard let total, let free, total > 0, (0...total).contains(free) else { return nil }
        self.total = total
        self.free = free
    }
}

/// Reads about the Mac's built-in drive.
final class StorageReader {
    private var saved = SlowValue<StorageSpace?>(lifetime: .seconds(60))
    private lazy var drivers = internalDrivers()

    deinit { drivers.forEach { IOObjectRelease($0) } }

    func space() -> StorageSpace? {
        saved.get {
            // A new URL each time, because URLs remember their first answer.
            let values = try? URL(filePath: "/").resourceValues(
                forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]
            )
            return StorageSpace(
                total: values?.volumeTotalCapacity.map(Int64.init),
                free: values?.volumeAvailableCapacityForImportantUsage
            )
        }
    }

    /// Bytes read (incoming) and written (outgoing) since startup.
    func counters() -> [String: ByteRates.Counter]? {
        var result: [String: ByteRates.Counter] = [:]
        for (index, driver) in drivers.enumerated() {
            let property = IORegistryEntryCreateCFProperty(driver, "Statistics" as CFString, kCFAllocatorDefault, 0)
            guard let statistics = property?.takeRetainedValue() as? [String: Any],
                  let read = statistics["Bytes (Read)"] as? UInt64,
                  let written = statistics["Bytes (Write)"] as? UInt64 else { return nil }
            result["\(index)"] = ByteRates.Counter(incoming: read, outgoing: written)
        }
        return result.isEmpty ? nil : result
    }

    private func internalDrivers() -> [io_registry_entry_t] {
        var services: io_iterator_t = 0
        let matching = IOServiceMatching("IOBlockStorageDriver")
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &services) == KERN_SUCCESS else { return [] }
        defer { IOObjectRelease(services) }
        var result: [io_registry_entry_t] = []
        while case let driver = IOIteratorNext(services), driver != 0 {
            let protocolInfo = IORegistryEntrySearchCFProperty(
                driver, kIOServicePlane, "Protocol Characteristics" as CFString, kCFAllocatorDefault,
                IOOptionBits(kIORegistryIterateRecursively | kIORegistryIterateParents)
            ) as? [String: Any]
            if protocolInfo?["Physical Interconnect Location"] as? String == "Internal" {
                result.append(driver)
            } else {
                IOObjectRelease(driver)
            }
        }
        return result
    }
}
