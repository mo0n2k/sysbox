/// Page counts from the kernel's virtual memory statistics.
struct MemoryPages: Equatable {
    /// Anonymous memory that belongs to apps.
    var anonymous: UInt64
    /// Memory apps have marked as disposable.
    var purgeable: UInt64
    var wired: UInt64
    var compressor: UInt64

    /// Activity Monitor's "Memory Used": app memory + wired + compressed.
    func usedBytes(pageSize: UInt64) -> UInt64 {
        let app = anonymous > purgeable ? anonymous - purgeable : 0
        return (app + wired + compressor) * pageSize
    }
}

enum MemoryPressure: Int32 {
    case normal = 1
    case warning = 2
    case critical = 4

    var label: String {
        switch self {
        case .normal: "normal"
        case .warning: "warning"
        case .critical: "critical"
        }
    }
}
