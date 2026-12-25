import SwiftUI

struct GPUView: View {
    let module: GPUModule

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.rowSpacing) {
            StatHeader(label: "gpu", value: Format.percent(module.reading?.usage))
            ThinBar(fraction: module.reading?.usage)
            HistoryGraph(history: module.history)
            StatRow(label: "clock", value: Format.clock(megahertz: module.reading?.megahertz))
        }
    }
}
