import Darwin

/// Counts Wi-Fi and Ethernet only. VPN, bridge and loopback traffic either passes
/// through those as well, and would count twice, or never leaves the Mac.
struct NetworkReader {
    static func isCounted(_ name: String) -> Bool {
        name.hasPrefix("en") && name.count > 2 && name.dropFirst(2).allSatisfy(\.isNumber)
    }

    /// Bytes per interface. Uses the interface MIB, because on macOS 27
    /// `getifaddrs` cuts its counters to 32 bits (found by macmon).
    func counters() -> [String: ByteRates.Counter]? {
        let generic: [Int32] = [CTL_NET, PF_LINK, NETLINK_GENERIC]
        guard let count = Self.read(generic + [IFMIB_SYSTEM, IFMIB_IFCOUNT], Int32(0)), count > 0 else { return nil }
        var result: [String: ByteRates.Counter] = [:]
        for index in 1...count {
            guard let row = Self.read(generic + [IFMIB_IFDATA, index, IFDATA_GENERAL], ifmibdata()) else { continue }
            let name = withUnsafeBytes(of: row.ifmd_name) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
            guard Self.isCounted(name) else { continue }
            result[name] = ByteRates.Counter(incoming: row.ifmd_data.ifi_ibytes, outgoing: row.ifmd_data.ifi_obytes)
        }
        return result.isEmpty ? nil : result
    }

    /// The Mac's address on the local network, not the VPN's.
    func localAddress() -> String? {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0 else { return nil }
        defer { freeifaddrs(list) }
        for entry in sequence(first: list, next: { $0?.pointee.ifa_next }) {
            guard let entry = entry?.pointee, let address = entry.ifa_addr,
                  address.pointee.sa_family == UInt8(AF_INET),
                  entry.ifa_flags & UInt32(IFF_RUNNING) != 0,
                  Self.isCounted(String(cString: entry.ifa_name)) else { continue }
            var text = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard getnameinfo(
                address, socklen_t(address.pointee.sa_len), &text, socklen_t(text.count), nil, 0, NI_NUMERICHOST
            ) == 0 else { continue }
            let ip = String(decoding: text.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
            // 169.254 addresses mean the network never gave this Mac a real one.
            if !ip.hasPrefix("169.254.") { return ip }
        }
        return nil
    }

    private static func read<T: BitwiseCopyable>(_ name: [Int32], _ initial: T) -> T? {
        var name = name
        var value = initial
        var size = MemoryLayout<T>.size
        guard sysctl(&name, UInt32(name.count), &value, &size, nil, 0) == 0, size == MemoryLayout<T>.size else { return nil }
        return value
    }
}
