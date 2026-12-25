import Foundation
import IOKit.ps

/// macOS's list of batteries, with those of AirPods, a watch, mice and so on. The public
/// call leaves out these accessories. `IOPSCopyPowerSourcesByType` has them, but isn't in
/// the SDK. macOS's Batteries widget gets its devices from this list too.
enum PowerSourceList {
    private typealias CopyByType = @convention(c) (Int32) -> Unmanaged<CFTypeRef>?
    private static let allSources: Int32 = 0

    /// Looked up while running, so that sysbox still opens if macOS removes it.
    private static let copyByType = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "IOPSCopyPowerSourcesByType")
        .map { unsafeBitCast($0, to: CopyByType.self) }

    /// One description per battery, or `nil` if macOS no longer answers.
    static func all() -> [[String: Any]]? { copyByType?(allSources).map { descriptions($0.takeRetainedValue()) } }

    /// Only the Mac's own battery and a UPS, from the public call.
    static func own() -> [[String: Any]] {
        IOPSCopyPowerSourcesInfo().map { descriptions($0.takeRetainedValue()) } ?? []
    }

    private static func descriptions(_ info: CFTypeRef) -> [[String: Any]] {
        let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as [CFTypeRef]? ?? []
        return list.compactMap { IOPSGetPowerSourceDescription(info, $0)?.takeUnretainedValue() as? [String: Any] }
    }
}
