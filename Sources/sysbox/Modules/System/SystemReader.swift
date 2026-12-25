import Darwin
import Foundation

struct SystemReader {
    let version: String = {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        let patch = version.patchVersion > 0 ? ".\(version.patchVersion)" : ""
        return "\(version.majorVersion).\(version.minorVersion)\(patch)"
    }()
    let chip = Sysctl.string("machdep.cpu.brand_string")

    /// Seconds since the Mac started, including sleep.
    func uptime(now: Date) -> Double? {
        guard let start = Sysctl.read("kern.boottime", into: timeval()), start.tv_sec > 0 else { return nil }
        let seconds = now.timeIntervalSince1970 - Double(start.tv_sec)
        return seconds >= 0 ? seconds : nil
    }
}
