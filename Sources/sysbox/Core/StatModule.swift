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

    var view: AnyView { get }
}
