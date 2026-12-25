import SwiftUI

struct RAMView: View {
    let module: RAMModule

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.rowSpacing) {
            StatHeader(label: "ram", value: Format.percent(module.fraction))
            ThinBar(fraction: module.fraction)
            HistoryGraph(history: module.history)
            StatRow(label: "used", value: Format.gigabytes(module.used))
            StatRow(label: "total", value: Format.gigabytes(module.total))
            StatRow(label: "pressure", value: module.pressure?.label ?? Format.missing)
            StatRow(label: "swap", value: Format.gigabytes(module.swap))
        }
    }
}
