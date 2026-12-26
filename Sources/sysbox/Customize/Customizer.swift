import Observation
import SwiftUI

/// A whole module, or one of its elements.
struct PanelPart: Hashable {
    var module: String
    var element: String?
}

/// Makes every change to the panel's content, whether from the menu or the customize
/// window, applies it to the desktop at once, and can undo it.
@MainActor
@Observable
final class Customizer {
    enum Section: String, CaseIterable {
        case parts, look, layout
    }

    struct Drag {
        var part: PanelPart
        var isFromPanel: Bool
        var location: CGPoint
        var slot: DropSlot?
    }

    private(set) var setup: PanelSetup
    /// What the desktop panel shows now.
    private(set) var columns: [[PanelBlock]] = []
    private(set) var panelSize = CGSize.zero
    private var undoStack: [PanelSetup] = []
    private var redoStack: [PanelSetup] = []
    var selection: PanelPart?
    var section = Section.parts
    private(set) var drag: Drag?
    var isConfirmingReset = false
    /// Of the preview.
    @ObservationIgnored let motion = MotionState()
    var savedThemes: [NamedTheme] {
        didSet { settings.savedThemes = savedThemes }
    }
    var themeName = ""
    var themeMessage: String?
    /// The slider or color that is being changed, so that one drag is one step to undo.
    @ObservationIgnored private var joined: (what: String, time: ContinuousClock.Instant)?

    /// Where everything is in the customize window.
    @ObservationIgnored var frames: [PanelPart: CGRect] = [:]
    @ObservationIgnored private var isDragCancelled = false
    @ObservationIgnored var panelFrame = CGRect.zero

    @ObservationIgnored private let monitor: Monitor
    @ObservationIgnored private let settings: Settings
    @ObservationIgnored private let panel: DesktopPanel

    init(monitor: Monitor, settings: Settings, panel: DesktopPanel) {
        self.monitor = monitor
        self.settings = settings
        self.panel = panel
        setup = settings.setup(for: monitor.modules)
        savedThemes = settings.savedThemes
        panel.onUpdate = { [weak self] in self?.panelUpdated() }
        panelUpdated()
    }

    var modules: [any StatModule] { monitor.modules }

    private func panelUpdated() {
        columns = panel.columns
        panelSize = PanelMetrics(theme: setup.theme, isSeparate: setup.arrangement.isSeparate).size(of: columns)
    }

    // MARK: Changes

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    /// Changes with the same `joining` name in quick succession become one step to undo.
    func change(joining what: String? = nil, _ edit: (inout PanelSetup) -> Void) {
        var new = setup
        edit(&new)
        guard new != setup else { return }
        let continues = what != nil && joined?.what == what && joined.map { $0.time.duration(to: .now) < .seconds(1) } == true
        joined = what.map { ($0, .now) }
        if !continues { undoStack.append(setup) }
        if undoStack.count > 100 { undoStack.removeFirst() }
        redoStack = []
        apply(new)
    }

    func undo() {
        guard let last = undoStack.popLast() else { return }
        joined = nil
        redoStack.append(setup)
        apply(last)
    }

    func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(setup)
        apply(next)
    }

    func reset() {
        change { new in
            new = PanelSetup(modules: monitor.modules.map { PanelSetup.Module($0, isOn: $0.enabledByDefault) })
        }
    }

    private func apply(_ new: PanelSetup) {
        let old = setup
        setup = new
        if new.modules != old.modules { settings.saveLayout(new) }
        settings.display = new.display
        if new.arrangement != old.arrangement { settings.arrangement = new.arrangement }
        if new.theme != old.theme { settings.theme = new.theme }
        if new.isAnimated != old.isAnimated { settings.isAnimated = new.isAnimated }
        if new.refreshSeconds != old.refreshSeconds { monitor.setRefresh(seconds: new.refreshSeconds) }
        for module in monitor.modules where new[module.id]?.isOn != old[module.id]?.isOn {
            monitor.setEnabled(new[module.id]?.isOn == true, for: module)
        }
        if let selection, !isShown(selection) { self.selection = nil }
        panel.update()
    }

    // MARK: Parts

    func isShown(_ part: PanelPart) -> Bool {
        guard let module = setup[part.module], module.isOn else { return false }
        return part.element.map(module.shown.contains) ?? true
    }

    func setShown(_ part: PanelPart, _ shown: Bool) {
        guard shown != isShown(part) else { return }
        change { setup in
            switch (part.element, shown) {
            case (nil, _): setup.setModule(part.module, on: shown)
            case (let element?, true): setup.placeElement(element, in: part.module)
            case (let element?, false): setup.removeElement(element, from: part.module)
            }
        }
    }

    func removeSelection() {
        if let selection { setShown(selection, false) }
    }

    func canMove(_ part: PanelPart, by step: Int) -> Bool {
        guard isShown(part), let (index, count) = position(of: part) else { return false }
        return (0..<count).contains(index + step)
    }

    /// Moves a part one step up (-1) or down (1).
    func move(_ part: PanelPart, by step: Int) {
        guard canMove(part, by: step), let (index, _) = position(of: part) else { return }
        place(part, at: step > 0 ? index + 2 : index - 1)
    }

    func moveSelection(by step: Int) {
        if let selection { move(selection, by: step) }
    }

    private func position(of part: PanelPart) -> (index: Int, count: Int)? {
        let list = part.element == nil ? setup.on.map(\.id) : setup[part.module]?.shown ?? []
        return list.firstIndex(of: part.element ?? part.module).map { ($0, list.count) }
    }

    private func place(_ part: PanelPart, at index: Int) {
        change { setup in
            if let element = part.element, setup[part.module]?.isOn == true {
                setup.placeElement(element, in: part.module, at: index)
            } else {
                // An element of a module that is off brings the module along.
                if let element = part.element { setup.placeElement(element, in: part.module) }
                setup.placeModule(part.module, at: index)
            }
        }
        selection = part
    }

    /// Selects the next (1) or previous (-1) part of the panel.
    func select(step: Int) {
        let parts = setup.on.flatMap { module in
            [PanelPart(module: module.id)] + module.shown.map { PanelPart(module: module.id, element: $0) }
        }
        guard !parts.isEmpty else { return }
        guard let selection, let index = parts.firstIndex(of: selection) else {
            selection = step > 0 ? parts.first : parts.last
            return
        }
        self.selection = parts[min(max(index + step, 0), parts.count - 1)]
    }

    func title(of part: PanelPart) -> String {
        guard let module = monitor.modules.first(where: { $0.id == part.module }) else { return part.module }
        guard let element = part.element else { return module.title }
        return "\(module.title): \(module.elements.first { $0.id == element }?.title ?? element)"
    }

    // MARK: Dragging

    /// The element at a point of the preview, or the module when the point is on its handle.
    func part(at point: CGPoint) -> PanelPart? {
        for module in setup.on {
            let whole = PanelPart(module: module.id)
            guard let frame = frames[whole], frame.insetBy(dx: 0, dy: -4).contains(CGPoint(x: frame.midX, y: point.y)),
                  (frame.minX - 18...frame.maxX + 4).contains(point.x) else { continue }
            if point.x < frame.minX - 2 { return whole }
            let elements = visibleElements(of: module)
            return elements.min { distance(frames[$0], point.y) < distance(frames[$1], point.y) }
        }
        return nil
    }

    private func distance(_ frame: CGRect?, _ y: CGFloat) -> CGFloat {
        frame.map { max($0.minY - y, y - $0.maxY, 0) } ?? .infinity
    }

    func dragged(_ part: PanelPart, to location: CGPoint, fromPanel: Bool) {
        guard !isDragCancelled else { return }
        drag = Drag(part: part, isFromPanel: fromPanel, location: location, slot: slot(for: part, at: location))
    }

    /// Away from the panel, a part from the panel is removed and a new one is not added.
    func dropped() {
        isDragCancelled = false
        guard let drag else { return }
        self.drag = nil
        if let slot = drag.slot {
            place(drag.part, at: slot.index)
        } else if drag.isFromPanel {
            setShown(drag.part, false)
        }
    }

    /// Ignores the rest of the current drag.
    func cancelDrag() {
        guard drag != nil else { return }
        drag = nil
        isDragCancelled = true
    }

    private func slot(for part: PanelPart, at location: CGPoint) -> DropSlot? {
        guard panelFrame.insetBy(dx: -24, dy: -24).contains(location) else { return nil }
        let parts = if part.element != nil, let module = setup[part.module], module.isOn {
            visibleElements(of: module)
        } else {
            setup.on.map { PanelPart(module: $0.id) }
        }
        // An empty panel takes anything, without a line.
        guard !parts.isEmpty else { return DropSlot(index: 0, line: .zero) }
        guard var slot = DropSlot.nearest(to: location, in: parts.compactMap { frames[$0] }) else { return nil }
        // Counts the name too, which is in the list but not among the parts here.
        if let element = parts.first?.element, let shown = setup[part.module]?.shown, shown.count > parts.count {
            slot.index = slot.index < parts.count
                ? shown.firstIndex(of: parts[slot.index].element ?? element) ?? shown.count
                : shown.count
        }
        return slot
    }

    private func visibleElements(of module: PanelSetup.Module) -> [PanelPart] {
        module.shown.filter { !(setup.namesAreInBorder && $0 == "title") }.map { PanelPart(module: module.id, element: $0) }
    }
}
