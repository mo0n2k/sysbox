import SwiftUI

@MainActor
@Observable
final class CPUModule: StatModule {
    let id = "cpu"
    let title = "cpu"
    let enabledByDefault = true

    private(set) var usage: CPUUsage?
    private(set) var groups: [CoreGroup]
    private(set) var load: [Double]?
    private(set) var clocks: CPUClockReader.Clocks?
    private(set) var history = History()

    @ObservationIgnored private let reader = CPUReader()
    @ObservationIgnored private lazy var clockReader = CPUClockReader()
    @ObservationIgnored private let kinds: [Int: CoreKind]
    @ObservationIgnored private let noCores: [Double?]
    @ObservationIgnored private var lastTicks: [CoreTicks]?

    init() {
        kinds = reader.coreKinds()
        // Lay out every core from the start, so the panel doesn't resize on the first reading.
        noCores = Array(repeating: nil, count: ProcessInfo.processInfo.processorCount)
        groups = CoreGroup.make(cores: noCores, kinds: kinds)
    }

    func refresh() {
        let ticks = reader.ticks()
        if let lastTicks {
            usage = ticks.flatMap { CPUUsage(from: lastTicks, to: $0) }
            history.append(usage?.total)
        }
        lastTicks = ticks
        groups = CoreGroup.make(cores: usage?.cores ?? noCores, kinds: kinds)
        load = reader.loadAverage()
        clocks = clockReader.read()
    }

    func reset(missed: Int) {
        lastTicks = nil
        clockReader.reset()
        clocks = nil
        usage = nil
        history.skip(missed)
    }

    var view: AnyView { AnyView(CPUView(module: self)) }
}
