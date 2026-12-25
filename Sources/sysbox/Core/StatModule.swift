import SwiftUI

/// The one interface every stat implements. See AGENTS.md for how to add one.
@MainActor
protocol StatModule: AnyObject {
    /// Stable identifier used in saved settings. Never rename it.
    var id: String { get }
    /// Lowercase name shown in the menu.
    var title: String { get }
    var enabledByDefault: Bool { get }

    /// Read the hardware once. Only called while the module is on.
    func refresh()
    /// Forget earlier readings, because sampling stopped. `missed` is how many
    /// readings were skipped, for the gap in the graph.
    func reset(missed: Int)

    /// The parts of this module, in their default order. The list never changes
    /// while the app runs, and each part keeps a fixed height.
    var elements: [StatElement] { get }
    /// The elements on the panel now. Skip costly readings that none of them need.
    func use(_ elements: Set<String>)
}

extension StatModule {
    func use(_ elements: Set<String>) {}
}

/// One part of a module, such as its number, bar, graph or a row.
struct StatElement: Identifiable {
    /// Decides the height, which must not depend on the readings.
    enum Kind: Equatable {
        case header, bar, graph, rows(Int)
        /// Places for things that come and go, each with a bar below its first row.
        case meters(Int, rows: Int = 1)

        func height(_ theme: Theme) -> CGFloat {
            switch self {
            case .header: theme.headerHeight
            case .bar: theme.barHeight
            case .graph: theme.graphHeight
            case .rows(let count): theme.rowHeight * CGFloat(count) + theme.rowSpacing * CGFloat(max(count - 1, 0))
            case .meters(let count, let rows):
                ((theme.rowHeight + theme.meterSpacing) * CGFloat(rows) + theme.barHeight) * CGFloat(count)
                    + theme.rowSpacing * CGFloat(max(count - 1, 0))
            }
        }
    }

    /// Unique within its module. Saved layouts use it, so never rename it.
    let id: String
    /// Shown in the customize window.
    let title: String
    /// The elements this one can stand in for. Such an element starts hidden.
    let replaces: [String]
    /// Whether it shows only after someone adds it.
    let startsHidden: Bool
    let kind: Kind
    let content: @MainActor () -> AnyView

    init<Content: View>(_ id: String, _ kind: Kind = .rows(1), title: String? = nil, replaces: [String] = [], startsHidden: Bool = false, @ViewBuilder content: @escaping @MainActor () -> Content) {
        self.id = id
        self.title = title ?? id.replacing(/[A-Z]/) { " " + $0.output.lowercased() }
        self.replaces = replaces
        self.startsHidden = startsHidden || !replaces.isEmpty
        self.kind = kind
        self.content = { AnyView(content()) }
    }
}
