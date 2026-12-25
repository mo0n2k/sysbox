/// Time counters for one core since boot. The kernel's 32-bit counters wrap around.
struct CoreTicks: Equatable {
    var user: UInt32
    var system: UInt32
    var idle: UInt32
    var nice: UInt32
}

struct CPUUsage: Equatable {
    /// 0...1 for each core, in kernel order. `nil` if a core's counters didn't move.
    var cores: [Double?]
    var total: Double

    /// `nil` if the two readings can't be compared.
    init?(from old: [CoreTicks], to new: [CoreTicks]) {
        guard !new.isEmpty, old.count == new.count else { return nil }
        var busySum: UInt64 = 0
        var allSum: UInt64 = 0
        cores = zip(old, new).map { old, new in
            let busy = UInt64(new.user &- old.user) + UInt64(new.system &- old.system) + UInt64(new.nice &- old.nice)
            let all = busy + UInt64(new.idle &- old.idle)
            busySum += busy
            allSum += all
            return all > 0 ? Double(busy) / Double(all) : nil
        }
        guard allSum > 0 else { return nil }
        total = Double(busySum) / Double(allSum)
    }
}

enum CoreKind: Equatable {
    case performance, efficiency
}

struct CoreGroup: Equatable {
    var label: String
    var cores: [Double?]

    var average: Double? {
        let known = cores.compactMap { $0 }
        return known.isEmpty ? nil : known.reduce(0, +) / Double(known.count)
    }

    /// Splits cores by kind. If any kind is unknown, all cores stay in one unlabeled group.
    static func make(cores: [Double?], kinds: [Int: CoreKind]) -> [CoreGroup] {
        let known = cores.indices.compactMap { kinds[$0] }
        guard known.count == cores.count else { return [CoreGroup(label: "cores", cores: cores)] }
        let groups: [(String, CoreKind)] = [("performance", .performance), ("efficiency", .efficiency)]
        return groups.compactMap { label, kind in
            let members = cores.indices.filter { known[$0] == kind }.map { cores[$0] }
            return members.isEmpty ? nil : CoreGroup(label: label, cores: members)
        }
    }
}
