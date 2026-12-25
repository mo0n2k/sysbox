import Foundation
import IOKit

// The request layout was learned from macmon by vladkens (MIT) and Stats by
// exelban (MIT). See THIRD_PARTY.md.

/// Reads sensors from the System Management Controller. Read-only, no admin rights.
final class SMC {
    private enum Command: UInt8 {
        case readValue = 5
        case readInfo = 9
    }

    /// Byte offsets in the 80-byte request and response.
    private enum Offset {
        static let key = 0
        static let info = 28
        static let size = 28
        static let type = 32
        static let result = 40
        static let command = 42
        static let value = 48
        static let end = 80
    }

    private var connection: io_connect_t = 0
    private var infoCache: [String: [UInt8]] = [:]

    init?() {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        guard IOServiceOpen(service, mach_task_self_, 0, &connection) == KERN_SUCCESS else { return nil }
    }

    deinit { IOServiceClose(connection) }

    /// `nil` if the key doesn't exist or isn't a decimal number.
    func float(_ key: String) -> Double? {
        let name = [UInt8](key.utf8)
        guard name.count == 4, let info = info(for: key, name: name) else { return nil }
        var request = Self.request(name, .readValue)
        request.replaceSubrange(Offset.info..<Offset.info + info.count, with: info)
        return call(request).flatMap { Self.decodeFloat(info: info, value: Array($0[Offset.value...])) }
    }

    /// `info` is the value's size and type, as two little-endian 32-bit numbers.
    static func decodeFloat(info: [UInt8], value: [UInt8]) -> Double? {
        guard info.count >= 8, value.count >= 4,
              Array(info[0..<4]) == [4, 0, 0, 0],
              Array(info[4..<8].reversed()) == [UInt8]("flt ".utf8) else { return nil }
        let bits = (0..<4).reduce(UInt32(0)) { $0 | UInt32(value[$1]) << (8 * UInt32($1)) }
        let number = Double(Float(bitPattern: bits))
        return number.isFinite ? number : nil
    }

    private func info(for key: String, name: [UInt8]) -> [UInt8]? {
        if let known = infoCache[key] { return known }
        guard let response = call(Self.request(name, .readInfo)) else { return nil }
        let info = Array(response[Offset.info..<Offset.info + 12])
        infoCache[key] = info
        return info
    }

    private static func request(_ name: [UInt8], _ command: Command) -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: Offset.end)
        bytes.replaceSubrange(Offset.key..<4, with: name.reversed())
        bytes[Offset.command] = command.rawValue
        return bytes
    }

    private func call(_ request: [UInt8]) -> [UInt8]? {
        var response = [UInt8](repeating: 0, count: Offset.end)
        var size = response.count
        let status = IOConnectCallStructMethod(connection, 2, request, request.count, &response, &size)
        guard status == KERN_SUCCESS, size == Offset.end, response[Offset.result] == 0 else { return nil }
        return response
    }
}
