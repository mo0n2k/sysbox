import Foundation
import IOKit

// The property names were learned from macmon by vladkens (MIT) and Stats by
// exelban (MIT). See THIRD_PARTY.md.

/// The speeds a cluster can run at, from undocumented tables in the I/O Registry.
enum FrequencyTable: String {
    case efficiency = "voltage-states1-sram"
    case performance = "voltage-states5-sram"
    case gpu = "voltage-states9"

    /// MHz, in the order of the states IOReport lists. Not always ascending:
    /// the M4's GPU has 1056 before 1053. `nil` if this Mac doesn't have the table.
    func read() -> [Double]? {
        var devices: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("AppleARMIODevice"), &devices) == KERN_SUCCESS
        else { return nil }
        defer { IOObjectRelease(devices) }
        while case let device = IOIteratorNext(devices), device != 0 {
            defer { IOObjectRelease(device) }
            let property = IORegistryEntryCreateCFProperty(device, rawValue as CFString, kCFAllocatorDefault, 0)
            if let data = property?.takeRetainedValue() as? Data { return Self.parse(data) }
        }
        return nil
    }

    /// Entries are pairs of little-endian 32-bit numbers: speed, then voltage.
    /// Speeds are in kHz or Hz depending on the chip. The GPU's "off" entry is 0.
    static func parse(_ data: Data) -> [Double]? {
        let bytes = [UInt8](data)
        guard !bytes.isEmpty, bytes.count % 8 == 0 else { return nil }
        let raw = stride(from: 0, to: bytes.count, by: 8)
            .map { start in (0..<4).reduce(0.0) { $0 + Double(bytes[start + $1]) * pow(256, Double($1)) } }
            .filter { $0 > 0 }
        guard let fastest = raw.max() else { return nil }
        // No chip runs at 100 GHz, so larger numbers can only be Hz.
        let mhz = raw.map { $0 / (fastest > 100_000_000 ? 1_000_000 : 1_000) }
        return mhz.allSatisfy { (50...10_000).contains($0) } ? mhz : nil
    }
}
