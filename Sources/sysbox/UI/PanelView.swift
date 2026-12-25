import SwiftUI

/// A module as the panel shows it, with only the chosen elements.
struct PanelBlock: Identifiable {
    let id: String
    let title: String
    let elements: [StatElement]

    @MainActor
    static func all(in setup: PanelSetup, modules: [any StatModule]) -> [PanelBlock] {
        setup.on.compactMap { entry in
            guard let module = modules.first(where: { $0.id == entry.id }) else { return nil }
            let elements = module.elements
            return PanelBlock(
                id: module.id, title: module.title,
                elements: entry.shown.compactMap { id in elements.first { $0.id == id } }
            )
        }
    }
}

struct PanelView: View {
    var columns: [[PanelBlock]] = []
    var display = DisplayOptions()
    /// Set in the customize window, where every part can be dragged.
    var customizer: Customizer?
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
        HStack(alignment: .top, spacing: Theme.columnSpacing) {
            ForEach(columns.indices, id: \.self) { index in
                VStack(alignment: .leading, spacing: Theme.moduleSpacing) {
                    ForEach(columns[index]) { block in
                        if let customizer {
                            BlockView(block: block, customizer: customizer).editable(block, customizer)
                        } else {
                            BlockView(block: block)
                        }
                    }
                }
                .frame(width: Theme.columnWidth)
            }
        }
        .font(Theme.font)
        .foregroundStyle(Theme.text)
        .environment(\.display, display)
        .padding(Theme.padding)
        .background(shape.fill(Theme.background.opacity(reduceTransparency ? 1 : Theme.backgroundOpacity)))
        .overlay(shape.strokeBorder(Theme.border))
        .fixedSize()
    }
}

private struct BlockView: View {
    let block: PanelBlock
    var customizer: Customizer?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.rowSpacing) {
            ForEach(block.elements) { element in
                if let customizer {
                    ElementView(element: element).editable(element, in: block, customizer)
                } else {
                    ElementView(element: element)
                }
            }
        }
    }
}

/// A view of its own, so a new reading redraws only the elements that show it.
struct ElementView: View {
    let element: StatElement

    var body: some View { element.content() }
}
