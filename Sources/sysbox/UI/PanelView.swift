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
            // A separate panel can have its name in the border instead.
            let shown = setup.namesAreInBorder ? entry.shown.filter { $0 != "title" } : entry.shown
            return PanelBlock(
                id: module.id, title: module.title,
                elements: shown.compactMap { id in elements.first { $0.id == id } }
            )
        }
    }
}

/// The sizes of a whole panel, or of separate panels side by side.
struct PanelMetrics {
    let theme: Theme
    let isSeparate: Bool

    private var verticalPadding: CGFloat { theme.titleInset + theme.topPadding + theme.bottomPadding }
    var outerWidth: CGFloat { isSeparate ? 0 : 2 * theme.padding }
    var outerHeight: CGFloat { isSeparate ? 0 : verticalPadding }
    var columnWidth: CGFloat { theme.columnWidth + (isSeparate ? 2 * theme.padding : 0) }
    var columnSpacing: CGFloat { isSeparate ? PanelPlacement.gap : theme.columnSpacing }
    var blockSpacing: CGFloat { isSeparate ? PanelPlacement.gap : theme.moduleSpacing }

    func height(_ block: PanelBlock) -> CGFloat { block.height(theme) + (isSeparate ? verticalPadding : 0) }

    func size(of columns: [[PanelBlock]]) -> CGSize {
        let heights = columns.map { $0.reduce(0) { $0 + height($1) } + blockSpacing * CGFloat($0.count - 1) }
        let count = CGFloat(columns.count)
        return CGSize(
            width: columnWidth * count + columnSpacing * max(count - 1, 0) + outerWidth,
            height: (heights.max() ?? 0) + outerHeight
        )
    }
}

struct PanelView: View {
    var columns: [[PanelBlock]] = []
    var display = DisplayOptions()
    var theme = Theme()
    /// Draws each module as a panel of its own.
    var isSeparate = false
    /// Set in the customize window, where every part can be dragged.
    var customizer: Customizer?
    /// `nil` while animation is off.
    var motion: MotionState?

    static let name = "sysbox"

    var body: some View {
        let metrics = PanelMetrics(theme: theme, isSeparate: isSeparate)
        let motion = motion?.isOn == true ? theme.activeMotion : .still
        let first = motion == .cursor ? columns.first?.first?.id : nil
        HStack(alignment: .top, spacing: metrics.columnSpacing) {
            ForEach(columns.indices, id: \.self) { index in
                VStack(alignment: .leading, spacing: metrics.blockSpacing) {
                    ForEach(columns[index]) { block in
                        let view = view(of: block).environment(\.hasCursor, first == block.id)
                        if isSeparate {
                            view.modifier(Framed(theme: theme, title: block.title, isEditable: customizer != nil))
                        } else if theme.separator != .none, block.id != columns[index].first?.id {
                            view.overlay(alignment: .top) {
                                SeparatorLine(theme: theme).offset(y: -metrics.blockSpacing / 2)
                            }
                        } else {
                            view
                        }
                    }
                }
                .frame(width: metrics.columnWidth)
            }
        }
        .font(theme.font)
        .foregroundStyle(theme.text)
        .environment(\.display, display)
        .environment(\.theme, theme)
        .environment(\.hidesNames, isSeparate && theme.showsTitle)
        .modifier(Framed(theme: isSeparate ? nil : theme, title: Self.name, isEditable: customizer != nil))
        .environment(\.motion, motion)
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

private struct Framed: ViewModifier {
    let theme: Theme?
    let title: String
    /// Its parts can be dragged, so they have to stay in the same view.
    var isEditable = false
    @Environment(\.motion) private var motion

    func body(content: Content) -> some View {
        if let theme {
            content
                .modifier(Outline(color: theme.needsOutline ? theme.outline : nil))
                .kept(motion.isConstant && theme.hasSoftShadows && !isEditable, fits: true)
                .padding(.horizontal, theme.padding)
                .padding(.bottom, theme.bottomPadding)
                .padding(.top, theme.topPadding)
                .background(PanelBackground(theme: theme, title: title))
                .padding(.top, theme.titleInset)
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
