import SwiftUI

/// A module as the panel shows it, with only the chosen elements.
struct PanelBlock: Identifiable {
    let id: String
    let title: String
    let elements: [StatElement]

    func height(_ theme: Theme) -> CGFloat {
        elements.reduce(0) { $0 + $1.kind.height(theme) } + theme.rowSpacing * CGFloat(max(elements.count - 1, 0))
    }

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

/// The sizes of a whole panel, or of separate panels side by side.
struct PanelMetrics {
    let theme: Theme
    let isSeparate: Bool

    private var innerPadding: CGFloat { isSeparate ? theme.padding : 0 }
    var outerPadding: CGFloat { isSeparate ? 0 : theme.padding }
    var columnWidth: CGFloat { theme.columnWidth + 2 * innerPadding }
    var columnSpacing: CGFloat { isSeparate ? PanelPlacement.gap : theme.columnSpacing }
    var blockSpacing: CGFloat { isSeparate ? PanelPlacement.gap : theme.moduleSpacing }

    func height(_ block: PanelBlock) -> CGFloat { block.height(theme) + 2 * innerPadding }

    func size(of columns: [[PanelBlock]]) -> CGSize {
        let heights = columns.map { $0.reduce(0) { $0 + height($1) } + blockSpacing * CGFloat($0.count - 1) }
        let count = CGFloat(columns.count)
        return CGSize(
            width: columnWidth * count + columnSpacing * max(count - 1, 0) + 2 * outerPadding,
            height: (heights.max() ?? 0) + 2 * outerPadding
        )
    }
}

struct PanelView: View {
    var columns: [[PanelBlock]] = []
    var display = DisplayOptions()
    var theme = Theme()
    /// Draws each module as a panel of its own, for the customize window.
    var isSeparate = false
    /// Set in the customize window, where every part can be dragged.
    var customizer: Customizer?

    var body: some View {
        let metrics = PanelMetrics(theme: theme, isSeparate: isSeparate)
        HStack(alignment: .top, spacing: metrics.columnSpacing) {
            ForEach(columns.indices, id: \.self) { index in
                VStack(alignment: .leading, spacing: metrics.blockSpacing) {
                    ForEach(columns[index]) { block in
                        if isSeparate {
                            view(of: block).padding(theme.padding).background(PanelBackground(theme: theme))
                        } else {
                            view(of: block)
                        }
                    }
                }
                .frame(width: metrics.columnWidth)
            }
        }
        .font(theme.font)
        .foregroundStyle(theme.text)
        .modifier(Outline(color: theme.needsOutline ? theme.outline : nil))
        .environment(\.display, display)
        .environment(\.theme, theme)
        .padding(metrics.outerPadding)
        .background { if !isSeparate { PanelBackground(theme: theme) } }
        .fixedSize()
    }

    @ViewBuilder
    private func view(of block: PanelBlock) -> some View {
        if let customizer {
            BlockView(block: block, customizer: customizer).editable(block, customizer)
        } else {
            BlockView(block: block)
        }
    }
}

/// Keeps text readable where the wallpaper shows through.
private struct Outline: ViewModifier {
    let color: Color?

    func body(content: Content) -> some View {
        if let color {
            content
                .shadow(color: color, radius: 0.6)
                .shadow(color: color.opacity(0.9), radius: 1.5)
                .shadow(color: color.opacity(0.6), radius: 5)
        } else {
            content
        }
    }
}

private struct BlockView: View {
    let block: PanelBlock
    var customizer: Customizer?
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: theme.rowSpacing) {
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
