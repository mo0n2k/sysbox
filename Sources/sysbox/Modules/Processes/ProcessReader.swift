import Darwin

/// Uses libproc inside the app. Without admin rights macOS only answers for the
/// user's own processes, so system processes are missing.
struct ProcessReader {
    /// CPU times are in Mach ticks, which aren't nanoseconds on Apple silicon.
    private let secondsPerTick: Double = {
        var base = mach_timebase_info_data_t()
        guard mach_timebase_info(&base) == KERN_SUCCESS, base.denom > 0 else { return .nan }
        return Double(base.numer) / Double(base.denom) / 1e9
    }()

    func samples() -> [ProcessSample] {
        guard secondsPerTick.isFinite else { return [] }
        let count = proc_listallpids(nil, 0)
        guard count > 0 else { return [] }
        var pids = [pid_t](repeating: 0, count: Int(count) + 64)
        let found = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.stride))
        return pids.prefix(Int(max(found, 0))).compactMap { pid in
            var info = rusage_info_v4()
            let status = withUnsafeMutablePointer(to: &info) {
                $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                    proc_pid_rusage(pid, RUSAGE_INFO_V4, $0)
                }
            }
            guard status == 0 else { return nil }
            return ProcessSample(
                pid: pid,
                startTime: info.ri_proc_start_abstime,
                cpuSeconds: Double(info.ri_user_time + info.ri_system_time) * secondsPerTick,
                memory: info.ri_phys_footprint
            )
        }
    }

    func name(of pid: Int32) -> String? {
        var path = [UInt8](repeating: 0, count: 4 * Int(MAXPATHLEN))
        let length = proc_pidpath(pid, &path, UInt32(path.count))
        guard length > 0 else { return nil }
        return String(decoding: path.prefix(Int(length)), as: UTF8.self).split(separator: "/").last.map(String.init)
    }
}
