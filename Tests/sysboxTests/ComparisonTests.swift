import Foundation
import Testing
@testable import sysbox

/// Prints readings to hold against `top` and `vm_stat`. See AGENTS.md.
@Test(.enabled(if: ProcessInfo.processInfo.environment["SYSBOX_COMPARE"] != nil))
func printReadings() async throws {
    let seconds = ProcessInfo.processInfo.environment["SYSBOX_COMPARE"].flatMap(Double.init) ?? 10
    let cpu = CPUReader()
    let ram = RAMReader()
    let clocks = CPUClockReader()
    let gpu = GPUReader()
    _ = clocks.read()
    _ = gpu.read()
    let before = try #require(cpu.ticks())
    try await Task.sleep(for: .seconds(seconds))
    let usage = CPUUsage(from: before, to: try #require(cpu.ticks()))
    let timer = ContinuousClock()
    var speed: CPUClockReader.Clocks?
    var gpuReading: GPUReader.Reading?
    let temperature = TemperatureReader()
    _ = temperature.read()
    var heat = TemperatureReader.Reading()
    print("SYSBOX cost: cpu clocks", timer.measure { speed = clocks.read() }, "gpu", timer.measure { gpuReading = gpu.read() },
          "temperature", timer.measure { heat = temperature.read() })
    print("SYSBOX p \(speed?.performance ?? -1) MHz, e \(speed?.efficiency ?? -1) MHz")
    print("SYSBOX gpu \((gpuReading?.usage ?? .nan) * 100)% \(gpuReading?.megahertz ?? -1) MHz")
    print("SYSBOX temperature cpu \(heat.cpu ?? -1) gpu \(heat.gpu ?? -1) battery \(heat.battery ?? -1)")
    for group in CoreGroup.make(cores: usage?.cores ?? [], kinds: cpu.coreKinds()) {
        print("SYSBOX \(group.label) \(group.cores.map(Format.percent))")
    }
    print("SYSBOX cpu \(usage.map { $0.total * 100 } ?? .nan)")
    print("SYSBOX load \(cpu.loadAverage()?.map(Format.load) ?? [])")
    print("SYSBOX ram used \(ram.used() ?? 0) swap \(ram.swapUsed() ?? 0) pressure \(ram.pressure()?.label ?? Format.missing)")
}

/// Prints this Mac's raw sensors, tables and state names, for work on `PrivateAPI`.
@Test(.enabled(if: ProcessInfo.processInfo.environment["SYSBOX_COMPARE"] != nil))
func printHardware() async throws {
    for table in [FrequencyTable.efficiency, .performance, .gpu] {
        print("SYSBOX \(table.rawValue) \(table.read()?.map(Int.init) ?? [])")
    }
    for (group, subgroup) in [("CPU Stats", "CPU Core Performance States"), ("GPU Stats", "GPU Performance States")] {
        let report = IOReportReader(group: group, subgroup: subgroup)
        _ = report?.read()
        try await Task.sleep(for: .seconds(1))
        for channel in report?.read() ?? [] {
            print("SYSBOX \(channel.channel) \(channel.states.map { "\($0.name)=\($0.time)" }.joined(separator: " "))")
        }
    }
    let smc = SMC()
    let keys = Sysctl.string("machdep.cpu.brand_string").flatMap(TemperatureKeys.init)
    for key in (keys?.cpu ?? []) + (keys?.gpu ?? []) {
        print("SYSBOX \(key) \(smc?.float(key).map { "\($0)" } ?? "missing")")
    }
}

/// Prints the phase 3 readings, averaged over a few seconds. Never prints the local address.
@Test(.enabled(if: ProcessInfo.processInfo.environment["SYSBOX_COMPARE"] != nil))
func printMoreReadings() async throws {
    var battery = BatteryReader()
    let network = NetworkReader()
    let storage = StorageReader()
    var netRates = ByteRates()
    var diskRates = ByteRates()
    let power = PowerSensor()
    let processes = ProcessReader()
    _ = netRates.update(network.counters())
    _ = diskRates.update(storage.counters())
    let before = processes.samples()
    var watts: [Double] = []
    for _ in 0..<10 {
        try await Task.sleep(for: .seconds(1))
        if let now = power.watts() { watts.append(now) }
    }
    print("SYSBOX battery \(battery.read())")
    print("SYSBOX network \(network.counters() ?? [:]) \(String(describing: netRates.update(network.counters())))")
    print("SYSBOX has a local address: \(network.localAddress() != nil)")
    print("SYSBOX storage \(String(describing: storage.space())) \(String(describing: diskRates.update(storage.counters())))")
    print("SYSBOX power \(watts.reduce(0, +) / Double(watts.count)) W average of \(watts.count)")
    let usages = ProcessUsage.between(before, processes.samples(), seconds: 10)
    for usage in ProcessUsage.top(5, of: usages, by: \.cpu) + ProcessUsage.top(5, of: usages, by: \.memory) {
        print("SYSBOX pid \(usage.pid) \(processes.name(of: usage.pid) ?? "?") \(Format.coreShare(usage.cpu)) \(Double(usage.memory) / 1_048_576) MB")
    }
}
