import Foundation
import SwiftUI
import Synchronization
import Testing
@testable import sysbox

private func mount(_ name: String, disk: Int32 = 9, flags: Int32 = MNT_LOCAL, device: String? = nil) -> Mount {
    Mount(id: .init(path: "/Volumes/\(name)", fileSystem: [disk, 1]), device: device ?? "/dev/disk\(disk)s1", flags: UInt32(flags))
}

private func space(_ total: Int64, _ free: Int64) -> StorageSpace { StorageSpace(total: total, free: free)! }

/// All with made-up volumes.
@Suite struct ExternalDriveReaderTests {
    private func reader(
        _ space: @escaping @Sendable (Mount) -> StorageSpace? = { _ in StorageSpace(total: 100, free: 40) },
        names: [String: String] = [:], clearable: Int64? = 0
    ) -> ExternalDriveReader {
        var reader = ExternalDriveReader()
        reader.isExternal = { $0 != "/dev/disk1s1" }
        reader.space = space
        reader.details = { .init(name: names[$0.id.path], freeWithClearable: clearable) }
        return reader
    }

    @Test func onlyVolumesThatPeopleUseCount() {
        #expect(mount("One").isShown)
        #expect(!mount("System", flags: MNT_LOCAL | MNT_DONTBROWSE).isShown)
        #expect(!mount("Snapshot", flags: MNT_LOCAL | MNT_SNAPSHOT).isShown)
        #expect(!mount("Server", flags: 0, device: "//server/share").isShown)
        #expect(!mount("Server", flags: 0).isShown)
        #expect(!Mount(id: .init(path: "/", fileSystem: []), device: "/dev/disk3s1", flags: UInt32(MNT_LOCAL)).isShown)
    }

    @Test func diskImagesAndBuiltInDrivesAreNotExternal() {
        #expect(ExternalDriveReader.isExternal(interconnect: "USB", location: "External", isRemovable: false))
        #expect(ExternalDriveReader.isExternal(interconnect: "Secure Digital", location: "Internal", isRemovable: true))
        #expect(!ExternalDriveReader.isExternal(interconnect: "Apple Fabric", location: "Internal", isRemovable: false))
        #expect(!ExternalDriveReader.isExternal(interconnect: "Virtual Interface", location: "File", isRemovable: true))
        #expect(!ExternalDriveReader.isExternal(interconnect: nil, location: nil, isRemovable: true))
    }

    @Test func noneOneAndSeveral() {
        var reader = reader()
        #expect(reader.read([]).isEmpty)
        #expect(reader.read([mount("Built-in", disk: 1)]).isEmpty)
        #expect(reader.read([mount("One")]).map(\.space) == [space(100, 40)])
        #expect(reader.read([mount("Two", disk: 8), mount("One")]).map(\.name) == ["One", "Two"])
    }

    @Test func sameNamesGetANumberAndKeepIt() {
        var reader = reader(names: ["/Volumes/Data": "Data", "/Volumes/Data 1": "Data"])
        let both = [mount("Data 1", disk: 8), mount("Data")]
        #expect(reader.read(both).map(\.name) == ["Data", "Data 2"])
        #expect(reader.read(both.reversed()).map(\.id.path) == ["/Volumes/Data", "/Volumes/Data 1"])
        #expect(reader.read([mount("a:b")]).map(\.name) == ["a/b"])
    }

    @Test func freeSpaceIncludesWhatCanBeClearedWhereKnown() {
        func free(_ clearable: Int64?) -> Int64? {
            var reader = reader(clearable: clearable)
            return reader.read([mount("One")])[0].space?.free
        }
        #expect(free(55) == 55)
        #expect(free(0) == 40)
        #expect(free(nil) == 40)
        #expect(free(500) == 100)
    }

    @Test func unreadableAndRemovedDrivesHaveNoNumber() {
        var broken = reader({ _ in nil })
        #expect(broken.read([mount("One")]) == [ExternalDrive(id: mount("One").id, name: "One", space: nil)])

        let asked = Atomic(0)
        var removed = reader({ _ in asked.add(1, ordering: .relaxed).newValue == 1 ? space(100, 40) : nil })
        #expect(removed.read([mount("One")]).map(\.space) == [nil])
    }

    @Test func detailsAreReadOnlyAfterSomethingWasWritten() {
        let free = Atomic(40), asked = Atomic(0)
        var reader = reader({ _ in space(100, Int64(free.load(ordering: .relaxed))) })
        reader.details = { _ in asked.add(1, ordering: .relaxed); return .init() }
        for _ in 0..<5 { _ = reader.read([mount("One")]) }
        #expect(asked.load(ordering: .relaxed) == 1)
        free.store(39, ordering: .relaxed)
        #expect(reader.read([mount("One")])[0].space?.free == 39)
        #expect(asked.load(ordering: .relaxed) == 2)
    }

    @Test func thisMacsVolumesCanBeListed() {
        let all = Mount.all()
        #expect(all.contains { $0.id.path == "/" && $0.space() != nil })
        #expect(all.allSatisfy { !$0.id.path.isEmpty })
        #expect(Mount(id: .init(path: "/", fileSystem: [1, 2]), device: "", flags: 0).space() == nil)
    }
}

@MainActor
@Suite struct ExternalDriveModuleTests {
    @Test func drivesComeAndGo() async throws {
        var mounts = [mount("One")]
        var reader = ExternalDriveReader()
        reader.isExternal = { _ in true }
        reader.space = { _ in StorageSpace(total: 100, free: 40) }
        reader.details = { _ in .init() }
        let module = StorageModule(mounts: { mounts }, driveReader: reader)
        let start = ContinuousClock.now
        func read(_ seconds: Int) async throws {
            module.refreshDrives(at: start + .seconds(seconds))
            while module.isReadingDrives { try await Task.sleep(for: .milliseconds(2)) }
        }
        module.use(["drives"])
        try await read(0)
        #expect(module.drives?.map(\.name) == ["One"])
        mounts.append(mount("Two", disk: 8))
        try await read(1)
        #expect(module.drives?.map(\.name) == ["One", "Two"])
        // A drive that is gone disappears at once, before anything is read.
        mounts.removeFirst()
        module.refreshDrives(at: start + .seconds(2))
        #expect(module.drives?.map(\.name) == ["Two"])
        while module.isReadingDrives { try await Task.sleep(for: .milliseconds(2)) }
        mounts = []
        try await read(3)
        #expect(module.drives == [])
        module.use(["number"])
        #expect(module.drives == nil)
    }

    @Test func aDriveThatHangsNeverBlocksAndLosesItsNumber() async throws {
        let isStuck = Atomic(false), gate = DispatchSemaphore(value: 0)
        var reader = ExternalDriveReader()
        reader.isExternal = { _ in true }
        reader.details = { _ in .init() }
        reader.space = { _ in
            if isStuck.load(ordering: .relaxed) { gate.wait() }
            return StorageSpace(total: 100, free: 40)
        }
        var mounts = [mount("One")]
        let module = StorageModule(mounts: { mounts }, driveReader: reader)
        module.use(["drives"])
        let start = ContinuousClock.now
        module.refreshDrives(at: start)
        while module.isReadingDrives { try await Task.sleep(for: .milliseconds(2)) }
        module.refreshDrives(at: start + .seconds(59))
        #expect(!module.isReadingDrives)
        isStuck.store(true, ordering: .relaxed)
        module.refreshDrives(at: start + .seconds(61))
        module.refreshDrives(at: start + .seconds(63))
        #expect(module.drives?.first?.space != nil)
        module.refreshDrives(at: start + .seconds(72))
        #expect(module.drives?.map(\.space) == [nil])
        mounts = []
        module.refreshDrives(at: start + .seconds(73))
        #expect(module.drives == [])
        isStuck.store(false, ordering: .relaxed)
        gate.signal()
        while module.isReadingDrives { try await Task.sleep(for: .milliseconds(2)) }
        // An answer about a drive that has gone meanwhile is dropped.
        #expect(module.drives == [])
    }

    @Test func nothingIsReadUnlessDrivesAreShown() {
        var asked = 0
        let module = StorageModule(mounts: { asked += 1; return [] })
        module.refresh()
        #expect(asked == 0)
        module.use(["drives"])
        module.refresh()
        #expect(asked == 1)
    }

    @Test func updatesNeverAddDrivesByThemselves() throws {
        for shown in [[:], ["storage": ["number", "free"]]] as [[String: [String]]] {
            let layout: [String: Any] = ["order": ["storage", "cpu"], "shown": shown, "hidden": ["storage": ["bar", "used", "read", "write"]]]
            let store = MemoryStore(["panel.layout.v1": layout, "module.storage.enabled": true])
            let storage = try #require(Settings(store: store).setup(for: ModuleRegistry.makeAll())["storage"])
            #expect(storage.shown == shown["storage"] ?? ["number", "bar", "used", "free", "read", "write"])
            #expect(storage.all.contains("drives"))
        }
    }

    /// The height is the same for any number of drives and any name, in every theme.
    @Test func drivesNeverChangeTheSize() {
        let names = ["A", String(repeating: "Very long name ", count: 12)]
        for theme in NamedTheme.builtIn.map(\.theme) + [Theme(textSize: 18, spacing: 1.6, width: 0.85), Theme(textSize: 9, spacing: 0.5)] {
            for (places, count) in [(2, 0), (2, 1), (2, 2), (2, 9), (4, 1), (4, 12)] {
                let drives = (0..<count).map {
                    ExternalDrive(id: mount("\($0)").id, name: names[($0 + 1) % 2], space: $0 == 1 ? nil : space(999_900_000_000, 1))
                }
                let view = NSHostingView(rootView: DriveRows(drives: drives, places: places)
                    .frame(width: theme.columnWidth).font(theme.font).environment(\.theme, theme))
                let size = CGSize(width: theme.columnWidth, height: StatElement.Kind.meters(places, rows: 2).height(theme))
                #expect(view.fittingSize == size)
                guard count == places else { continue }
                let list = NSHostingView(rootView: DriveRows(drives: drives, places: places).list.list
                    .frame(width: theme.columnWidth).font(theme.font).environment(\.theme, theme))
                #expect(list.fittingSize == size)
            }
        }
    }
}
