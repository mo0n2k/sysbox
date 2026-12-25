import SwiftUI

struct PanelView: View {
    let columns: [[any StatModule]]
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
        HStack(alignment: .top, spacing: Theme.columnSpacing) {
            ForEach(columns.indices, id: \.self) { index in
                VStack(alignment: .leading, spacing: Theme.moduleSpacing) {
                    ForEach(columns[index], id: \.id) { ModuleView(module: $0) }
                }
                .frame(width: Theme.columnWidth)
            }
        }
        .font(Theme.font)
        .foregroundStyle(Theme.text)
        .padding(Theme.padding)
        .background(shape.fill(Theme.background.opacity(reduceTransparency ? 1 : Theme.backgroundOpacity)))
        .overlay(shape.strokeBorder(Theme.border))
        .fixedSize()
    }
}

struct ModuleView: View {
    let module: any StatModule

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.rowSpacing) {
            ForEach(module.elements) { ElementView(element: $0) }
        }
        .font(Theme.font)
        .frame(width: Theme.columnWidth)
    }
}

/// A view of its own, so a new reading redraws only the elements that show it.
private struct ElementView: View {
    let element: StatElement

    var body: some View { element.content() }
}
