import SwiftUI

@MainActor
@Observable
final class StorageModule: StatModule {
    let id = "storage"
    let title = "storage"
    let enabledByDefault = false

    var space: StorageSpace?
    var speed: ByteRates.Speed?

    /// `nil` until they are read for the first time.
    var drives: [ExternalDrive]?

    @ObservationIgnored private lazy var reader = StorageReader()
    @ObservationIgnored private var rates = ByteRates()

    /// How often to look at the drives' space, and how long to wait for one that doesn't answer.
    static let driveInterval: Duration = .seconds(60)
    static let driveTimeout: Duration = .seconds(10)

    @ObservationIgnored private var showsDrives = false
    @ObservationIgnored private let mounts: () -> [Mount]
    @ObservationIgnored private var driveReader: ExternalDriveReader
    /// Of its own, because a failing drive could block it for long.
    @ObservationIgnored private let queue = DispatchQueue(label: "drives", qos: .utility)
    @ObservationIgnored private var mounted: [Mount.ID] = []
    @ObservationIgnored private var lastRead: (mounts: [Mount.ID], time: ContinuousClock.Instant)?
    @ObservationIgnored private(set) var isReadingDrives = false

    init(mounts: @escaping () -> [Mount] = Mount.all, driveReader: ExternalDriveReader = ExternalDriveReader()) {
        self.mounts = mounts
        self.driveReader = driveReader
    }

    func use(_ elements: Set<String>) {
        let needed = !elements.isDisjoint(with: ["drives", "moreDrives"])
        guard needed != showsDrives else { return }
        showsDrives = needed
        lastRead = nil
        if !needed { drives = nil }
    }

    func refresh() {
        if showsDrives { refreshDrives(at: .now) }
        space = reader.space()
        speed = rates.update(reader.counters())
    }

    /// Looks at the list of mounted volumes every time, which costs next to nothing, but reads the
    /// drives only when the list changed or after a minute.
    func refreshDrives(at now: ContinuousClock.Instant) {
        let list = mounts().filter(\.isShown)
        mounted = list.map(\.id)
        let present = drives?.filter { mounted.contains($0.id) }
        if present != drives { drives = present }
        let age = lastRead.map { $0.time.duration(to: now) }
        if isReadingDrives {
            // A number that can't be checked any more isn't shown.
            if let age, age > Self.driveTimeout { drives = drives?.map { ExternalDrive(id: $0.id, name: $0.name, space: nil) } }
            return
        }
        if let lastRead, let age, lastRead.mounts == mounted, age < Self.driveInterval { return }
        lastRead = (mounted, now)
        isReadingDrives = true
        let reader = driveReader
        queue.async { [weak self] in
            var reader = reader
            let drives = reader.read(list)
            let result = reader
            Task { @MainActor in self?.finished(drives, result) }
        }
    }

    private func finished(_ new: [ExternalDrive], _ reader: ExternalDriveReader) {
        driveReader = reader
        isReadingDrives = false
        guard showsDrives else { return }
        let present = new.filter { mounted.contains($0.id) }
        if present != drives { drives = present }
    }

    func reset(missed: Int) {
        rates.reset()
        speed = nil
    }
}

extension StorageModule {
    var elements: [StatElement] {
        [
            StatElement("number", .header) { StatHeader(label: "storage", value: Format.percent(self.space?.fraction)) },
            StatElement("bar", .bar) { ThinBar(fraction: self.space?.fraction) },
            StatElement("used") { StatRow(label: "used", value: Format.decimalBytes(self.space.map { Double($0.used) })) },
            StatElement("free") { StatRow(label: "free", value: Format.decimalBytes(self.space.map { Double($0.free) })) },
            StatElement("spacePair", title: "used / free", replaces: ["used", "free"]) {
                SpacePairRow(space: self.space)
            },
            StatElement("read") { SpeedRow(label: "read", bytesPerSecond: self.speed?.incoming) },
            StatElement("write") { SpeedRow(label: "write", bytesPerSecond: self.speed?.outgoing) },
            StatElement("speedPair", title: "read / write", replaces: ["read", "write"]) {
                SpeedPairRow(first: (self.speed?.incoming, "read"), second: (self.speed?.outgoing, "write"))
            },
            StatElement("drives", .meters(2, rows: 2), title: "up to 2 external drives", startsHidden: true) {
                DriveRows(drives: self.drives, places: 2)
            },
            StatElement("moreDrives", .meters(4, rows: 2), title: "up to 4 external drives", replaces: ["drives"]) {
                DriveRows(drives: self.drives, places: 4)
            },
        ]
    }
}

private struct SpacePairRow: View {
    let space: StorageSpace?

    var body: some View {
        PairRow(
            first: .init(text: Format.shortBytes(space.map { Double($0.used) }), name: "used", widest: "88.8 MB"),
            second: .init(text: Format.shortBytes(space.map { Double($0.free) }), name: "free", widest: "88.8 MB")
        )
    }
}

struct DriveRows: View {
    let drives: [ExternalDrive]?
    let places: Int

    var body: some View { list }

    var list: Places<ExternalDrive, some View> {
        Places(items: drives ?? [], count: places, rows: 2, note: drives == nil ? "" : "no external drives") { drive in
            StatRow(label: drive.name, value: Format.percent(drive.space?.fraction), truncation: .middle)
            ThinBar(fraction: drive.space?.fraction)
            SpacePairRow(space: drive.space)
        }
    }
}
