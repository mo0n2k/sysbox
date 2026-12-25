import Foundation
import Testing
@testable import sysbox

/// Prints readings to hold against `top` and `vm_stat`. See AGENTS.md.
@Test(.enabled(if: ProcessInfo.processInfo.environment["SYSBOX_COMPARE"] != nil))
func printReadings() async throws {
    let seconds = ProcessInfo.processInfo.environment["SYSBOX_COMPARE"].flatMap(Double.init) ?? 10
    let cpu = CPUReader()
    let ram = RAMReader()
    let before = try #require(cpu.ticks())
    try await Task.sleep(for: .seconds(seconds))
    let usage = CPUUsage(from: before, to: try #require(cpu.ticks()))
    for group in CoreGroup.make(cores: usage?.cores ?? [], kinds: cpu.coreKinds()) {
        print("SYSBOX \(group.label) \(group.cores.map(Format.percent))")
    }
    print("SYSBOX cpu \(usage.map { $0.total * 100 } ?? .nan)")
    print("SYSBOX load \(cpu.loadAverage()?.map(Format.load) ?? [])")
    print("SYSBOX ram used \(ram.used() ?? 0) swap \(ram.swapUsed() ?? 0) pressure \(ram.pressure()?.label ?? Format.missing)")
}
