import Darwin

/// Reads memory statistics through public Mach and sysctl calls.
struct RAMReader {
    private let host = mach_host_self()

    func total() -> UInt64? { Sysctl.read("hw.memsize", into: UInt64(0)) }

    func used() -> UInt64? {
        var stats = vm_statistics64()
        let words = MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride
        var count = mach_msg_type_number_t(words)
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: words) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        return MemoryPages(
            anonymous: UInt64(stats.internal_page_count),
            purgeable: UInt64(stats.purgeable_count),
            wired: UInt64(stats.wire_count),
            compressor: UInt64(stats.compressor_page_count)
        ).usedBytes(pageSize: UInt64(getpagesize()))
    }

    func swapUsed() -> UInt64? { Sysctl.read("vm.swapusage", into: xsw_usage())?.xsu_used }

    func pressure() -> MemoryPressure? {
        Sysctl.read("kern.memorystatus_vm_pressure_level", into: Int32(0)).flatMap(MemoryPressure.init)
    }
}
