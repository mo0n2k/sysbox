import SwiftUI

struct CPUView: View {
    let module: CPUModule

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.rowSpacing) {
            StatHeader(label: "cpu", value: Format.percent(module.usage?.total))
            ThinBar(fraction: module.usage?.total)
            HistoryGraph(history: module.history)
            ForEach(module.groups, id: \.label) { group in
                HStack(spacing: 0) {
                    Text(group.label).foregroundStyle(Theme.dimText)
                    Spacer(minLength: 0)
                    CoreBars(cores: group.cores)
                    Text(Format.percent(group.average)).frame(width: 40, alignment: .trailing)
                }
                .frame(height: Theme.rowHeight)
            }
            StatRow(label: "performance clock", value: Format.clock(megahertz: module.clocks?.performance))
            StatRow(label: "efficiency clock", value: Format.clock(megahertz: module.clocks?.efficiency))
            StatRow(
                label: "load",
                value: (0..<3).map { Format.load(module.load?[$0]) }.joined(separator: "  ")
            )
        }
    }
}
