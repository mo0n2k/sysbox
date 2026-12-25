import SwiftUI

@MainActor
@Observable
final class TemperatureModule: StatModule {
    let id = "temperature"
    let title = "temperature"
    let enabledByDefault = true

    private(set) var reading = TemperatureReader.Reading()

    @ObservationIgnored private lazy var reader = TemperatureReader()

    func refresh() { reading = reader.read() }
    func reset(missed: Int) {}

    var view: AnyView { AnyView(TemperatureView(module: self)) }
}
