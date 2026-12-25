import Darwin
import Foundation
import IOKit

/// Reads CPU counters through public Mach, libc and IOKit calls.
struct CPUReader {
    private let host = mach_host_self()

    func ticks() -> [CoreTicks]? {
        var coreCount: natural_t = 0
        var info: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0
        guard host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &coreCount, &info, &infoCount) == KERN_SUCCESS,
              let info else { return nil }
        defer {
            vm_deallocate(
                mach_task_self_,
                vm_address_t(UInt(bitPattern: info)),
                vm_size_t(infoCount) * vm_size_t(MemoryLayout<integer_t>.stride)
            )
        }
        let states = Int(CPU_STATE_MAX)
        guard Int(infoCount) == Int(coreCount) * states else { return nil }
        return (0..<Int(coreCount)).map { core in
            func value(_ state: Int32) -> UInt32 { UInt32(bitPattern: info[core * states + Int(state)]) }
            return CoreTicks(
                user: value(CPU_STATE_USER),
                system: value(CPU_STATE_SYSTEM),
                idle: value(CPU_STATE_IDLE),
                nice: value(CPU_STATE_NICE)
            )
        }
    }

    /// 1, 5 and 15 minute averages.
    func loadAverage() -> [Double]? {
        var load = [Double](repeating: 0, count: 3)
        return getloadavg(&load, 3) == 3 ? load : nil
    }

    /// Core number to kind, from the device tree. Cores it doesn't describe are left out.
    func coreKinds() -> [Int: CoreKind] {
        let cpus = IORegistryEntryFromPath(kIOMainPortDefault, "IODeviceTree:/cpus")
        guard cpus != 0 else { return [:] }
        defer { IOObjectRelease(cpus) }
        var children: io_iterator_t = 0
        guard IORegistryEntryGetChildIterator(cpus, "IODeviceTree", &children) == KERN_SUCCESS else { return [:] }
        defer { IOObjectRelease(children) }

        var kinds: [Int: CoreKind] = [:]
        while case let cpu = IOIteratorNext(children), cpu != 0 {
            defer { IOObjectRelease(cpu) }
            func property(_ key: String) -> Any? {
                IORegistryEntryCreateCFProperty(cpu, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
            }
            guard let id = property("logical-cpu-id") as? Int,
                  let type = (property("cluster-type") as? Data)?.first else { continue }
            switch type {
            case UInt8(ascii: "P"): kinds[id] = .performance
            case UInt8(ascii: "E"): kinds[id] = .efficiency
            default: break
            }
        }
        return kinds
    }
}
