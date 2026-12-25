struct ProcessSample: Equatable {
    var pid: Int32
    /// Tells apart two processes that had the same pid.
    var startTime: UInt64
    var cpuSeconds: Double
    var memory: UInt64
}

struct ProcessUsage: Equatable {
    var pid: Int32
    /// 1 is one core kept busy the whole time.
    var cpu: Double
    var memory: UInt64

    /// Processes that started or ended between the readings are left out.
    static func between(_ old: [ProcessSample], _ new: [ProcessSample], seconds: Double) -> [ProcessUsage] {
        guard seconds > 0 else { return [] }
        let before = Dictionary(old.map { ($0.pid, $0) }, uniquingKeysWith: { $1 })
        return new.compactMap { sample in
            guard let last = before[sample.pid], last.startTime == sample.startTime,
                  sample.cpuSeconds >= last.cpuSeconds else { return nil }
            return ProcessUsage(
                pid: sample.pid, cpu: (sample.cpuSeconds - last.cpuSeconds) / seconds, memory: sample.memory
            )
        }
    }

    static func top<Value: Comparable>(
        _ count: Int, of usages: [ProcessUsage], by value: (ProcessUsage) -> Value
    ) -> [ProcessUsage] {
        Array(usages.sorted { (value($0), $1.pid) > (value($1), $0.pid) }.prefix(count))
    }
}
