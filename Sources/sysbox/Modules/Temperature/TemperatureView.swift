import SwiftUI

struct TemperatureView: View {
    let module: TemperatureModule

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.rowSpacing) {
            StatHeader(label: "temperature", value: "")
            StatRow(label: "cpu", value: Format.temperature(module.reading.cpu))
            StatRow(label: "gpu", value: Format.temperature(module.reading.gpu))
            StatRow(label: "battery", value: Format.temperature(module.reading.battery))
        }
    }
}
