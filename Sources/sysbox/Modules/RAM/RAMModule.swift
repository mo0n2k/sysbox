import SwiftUI

@MainActor
@Observable
final class RAMModule: StatModule {
    let id = "ram"
    let title = "ram"
    let enabledByDefault = true

    private(set) var used: UInt64?
    private(set) var total: UInt64?
    private(set) var swap: UInt64?
    private(set) var pressure: MemoryPressure?
    private(set) var history = History()

    @ObservationIgnored private let reader = RAMReader()

    var fraction: Double? {
        guard let used, let total, total > 0 else { return nil }
        return Double(used) / Double(total)
    }

    func refresh() {
        used = reader.used()
        total = reader.total()
        swap = reader.swapUsed()
        pressure = reader.pressure()
        history.append(fraction)
    }

    func reset(missed: Int) {
        history.skip(missed)
    }

    var view: AnyView { AnyView(RAMView(module: self)) }
}
