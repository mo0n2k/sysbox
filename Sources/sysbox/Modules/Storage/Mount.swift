import Darwin

/// A mounted volume, as the kernel lists it.
struct Mount: Equatable, Sendable {
    /// Changes when another volume is mounted at the same path.
    struct ID: Hashable, Sendable {
        var path: String
        var fileSystem: [Int32]
    }

    var id: ID
    /// Such as "/dev/disk4s1".
    var device: String
    var flags: UInt32

    /// Whether Finder would show it as a volume on a disk: not the startup volume, a system
    /// or hidden volume, a snapshot or a network drive.
    var isShown: Bool {
        id.path != "/" && device.hasPrefix("/dev/disk") && flags & UInt32(MNT_LOCAL) != 0
            && flags & UInt32(MNT_DONTBROWSE | MNT_SNAPSHOT) == 0
    }

    /// Everything mounted now. Only copies what the kernel already knows, so it can't hang on
    /// a dead network drive, wake a disk or keep one busy. Takes about 0.02 ms.
    static func all() -> [Mount] {
        let count = getfsstat(nil, 0, MNT_NOWAIT)
        guard count > 0 else { return [] }
        // Room for a few more, in case a drive is plugged in just now.
        var list = Array(repeating: Darwin.statfs(), count: Int(count) + 8)
        let filled = getfsstat(&list, Int32(list.count * MemoryLayout<Darwin.statfs>.stride), MNT_NOWAIT)
        return list.prefix(Int(max(filled, 0))).map(Mount.init)
    }

    /// The size and free bytes. `nil` if the drive is gone, even when something else
    /// is at its path now.
    func space() -> StorageSpace? {
        var info = Darwin.statfs()
        guard statfs(id.path, &info) == 0, Mount(info).id == id else { return nil }
        return StorageSpace(
            total: Int64(clamping: info.f_blocks.multipliedReportingOverflow(by: UInt64(info.f_bsize)).partialValue),
            free: Int64(clamping: info.f_bavail.multipliedReportingOverflow(by: UInt64(info.f_bsize)).partialValue)
        )
    }
}

extension Mount {
    private init(_ info: Darwin.statfs) {
        func text<Bytes>(_ bytes: Bytes) -> String {
            withUnsafeBytes(of: bytes) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        }
        id = ID(path: text(info.f_mntonname), fileSystem: [info.f_fsid.val.0, info.f_fsid.val.1])
        device = text(info.f_mntfromname)
        flags = info.f_flags
    }
}
