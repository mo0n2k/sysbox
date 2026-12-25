import Darwin

enum Sysctl {
    /// Reads a fixed-size value. `T` must be a plain C type of the exact size the kernel returns.
    static func read<T: BitwiseCopyable>(_ name: String, into initial: T) -> T? {
        var value = initial
        var size = MemoryLayout<T>.size
        guard sysctlbyname(name, &value, &size, nil, 0) == 0, size == MemoryLayout<T>.size else { return nil }
        return value
    }
}
