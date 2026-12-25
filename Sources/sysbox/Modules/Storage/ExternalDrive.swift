import Foundation
import IOKit

/// A volume on a drive that is plugged in.
struct ExternalDrive: Equatable, Sendable {
    var id: Mount.ID
    var name: String
    /// `nil` when it can't be read.
    var space: StorageSpace?
}

/// Finds the external drives among the mounted volumes and reads their space. Never opens a
/// file on them, so they can be ejected and can sleep. A failing drive can take long to
/// answer, so this must not run on the main thread.
struct ExternalDriveReader: Sendable {
    struct Details: Equatable, Sendable {
        var name: String?
        /// Includes space macOS can clear when it is needed. 0 if the format doesn't have that.
        var freeWithClearable: Int64?
    }

    private struct Known {
        var isExternal: Bool
        var space: StorageSpace?
        var details = Details()
    }

    var isExternal: @Sendable (_ device: String) -> Bool = Self.isExternal
    var space: @Sendable (Mount) -> StorageSpace? = { $0.space() }
    var details: @Sendable (Mount) -> Details = Self.details
    private var known: [Mount.ID: Known] = [:]

    init() {}

    mutating func read(_ mounts: [Mount]) -> [ExternalDrive] {
        var drives: [ExternalDrive] = []
        var now: [Mount.ID: Known] = [:]
        for mount in mounts {
            var drive = known[mount.id] ?? Known(isExternal: isExternal(mount.device))
            defer { now[mount.id] = drive }
            guard drive.isExternal else { continue }
            var space = space(mount)
            // The details may need the disk, so ask only when something was written since.
            if let plain = space, plain != drive.space {
                drive.details = details(mount)
                // It may have been unplugged meanwhile.
                if self.space(mount) == nil { space = nil }
            }
            drive.space = space
            let free = space.map { min(max($0.free, drive.details.freeWithClearable ?? 0), $0.total) }
            drives.append(ExternalDrive(
                id: mount.id, name: drive.details.name ?? Self.name(ofPath: mount.id.path),
                space: StorageSpace(total: space?.total, free: free)
            ))
        }
        known = now
        return Self.named(drives)
    }

    /// Sorted by name, with a number after a name that is there twice.
    private static func named(_ drives: [ExternalDrive]) -> [ExternalDrive] {
        var counts: [String: Int] = [:]
        return drives.sorted { ($0.name, $0.id.path) < ($1.name, $1.id.path) }.map { drive in
            var drive = drive
            let count = counts[drive.name, default: 0] + 1
            counts[drive.name] = count
            if count > 1 { drive.name += " \(count)" }
            return drive
        }
    }

    /// A slash in a name is a colon in the path.
    private static func name(ofPath path: String) -> String {
        (path.split(separator: "/").last.map(String.init) ?? path).replacing(":", with: "/")
    }

    private static func details(_ mount: Mount) -> Details {
        // A new URL each time, because URLs remember their first answer.
        let values = try? URL(filePath: mount.id.path).resourceValues(
            forKeys: [.volumeNameKey, .volumeAvailableCapacityForImportantUsageKey]
        )
        return Details(
            name: values?.volumeName.flatMap { $0.isEmpty ? nil : $0 },
            freeWithClearable: values?.volumeAvailableCapacityForImportantUsage
        )
    }

    /// Asks the I/O Registry, not the drive. An opened disk image isn't a drive, but a card in the
    /// Mac's own slot is.
    private static func isExternal(_ device: String) -> Bool {
        let name = String(device.dropFirst("/dev/".count))
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOBSDNameMatching(kIOMainPortDefault, 0, name))
        guard service != 0 else { return false }
        defer { IOObjectRelease(service) }
        func property(_ key: String) -> Any? {
            IORegistryEntrySearchCFProperty(
                service, kIOServicePlane, key as CFString, kCFAllocatorDefault,
                IOOptionBits(kIORegistryIterateRecursively | kIORegistryIterateParents)
            )
        }
        guard let connection = property("Protocol Characteristics") as? [String: Any] else { return false }
        return isExternal(
            interconnect: connection["Physical Interconnect"] as? String,
            location: connection["Physical Interconnect Location"] as? String, isRemovable: property("Removable") as? Bool == true
        )
    }

    static func isExternal(interconnect: String?, location: String?, isRemovable: Bool) -> Bool {
        guard let location, interconnect != "Virtual Interface", location != "File" else { return false }
        return location != "Internal" || isRemovable
    }
}
