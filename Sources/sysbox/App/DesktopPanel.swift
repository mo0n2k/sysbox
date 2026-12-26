import AppKit

/// Everything on the desktop: one panel, or one for each module.
@MainActor
final class DesktopPanel {
    private let settings: Settings
    private let monitor: Monitor
    private lazy var combined = PanelWindow { [weak self] in self?.combinedDragEnded() }
    private var separate: [String: PanelWindow] = [:]
    /// Where the separate panels are, or are gliding to.
    private(set) var placed: [String: CGRect] = [:]
    /// The modules as columns, in order. Empty while every module is off.
    private(set) var columns: [[PanelBlock]] = []
    var onUpdate: (() -> Void)?

    /// The window of the single panel.
    var window: NSPanel { combined.window }

    /// Everything on the desktop, by module. The single panel has no module.
    var panels: [String?: PanelWindow] {
        separate.isEmpty ? [nil: combined] : Dictionary(uniqueKeysWithValues: separate.map { ($0, $1) })
    }

    /// Which modules each window on the desktop shows.
    var windows: [(window: NSPanel, modules: Set<String>)] {
        if !separate.isEmpty { return separate.map { ($1.window, [$0]) } }
        return columns.isEmpty ? [] : [(combined.window, Set(columns.joined().map(\.id)))]
    }

    init(monitor: Monitor, settings: Settings) {
        self.monitor = monitor
        self.settings = settings
        update()
    }

    /// Applies the settings. Also called when modules or screens change.
    func update() {
        defer { onUpdate?() }
        let setup = settings.setup(for: monitor.modules)
        for module in monitor.modules { module.use(Set(setup[module.id]?.shown ?? [])) }
        let blocks = PanelBlock.all(in: setup, modules: monitor.modules)
        columns = columns(of: blocks, setup: setup)
        if setup.arrangement.isSeparate {
            combined.hide()
            updateSeparate(blocks, setup)
        } else {
            separate.values.forEach { $0.hide() }
            separate = [:]
            placed = [:]
            updateCombined(setup)
        }
    }

    /// Only panels in `windows` may move.
    func setMoving(_ windows: Set<NSWindow>) {
        for panel in panels.values { panel.setMoving(windows.contains(panel.window)) }
    }

    func setSnapping(_ on: Bool) {
        if window.isVisible { saveTopLeft(of: window.frame) }
        settings.snapsToEdges = on
        settings.snapSpot = nil
        if on, !settings.isLocked { snapSeparate() }
        update()
    }

    private var screens: [CGRect] { NSScreen.screens.map(\.visibleFrame) }

    private func show(_ panel: PanelWindow, at frame: CGRect) {
        // Between the desktop icons and normal windows, unless it floats.
        panel.window.level = settings.floatsOnTop
            ? .floating
            : NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        panel.window.ignoresMouseEvents = settings.isLocked
        panel.show(at: frame)
    }

    // MARK: One panel

    private func updateCombined(_ setup: PanelSetup) {
        guard !columns.isEmpty else {
            combined.hide()
            return
        }
        let size = combined.setContent(PanelView(columns: columns, display: setup.display, theme: setup.theme), isAnimated: setup.isAnimated)
        // The saved position is kept even when its screen is missing, so the panel
        // goes back there once the screen returns.
        var frame = CGRect(origin: .zero, size: size)
        frame.origin = PanelPlacement.origin(savedTopLeft: settings.panelTopLeft, size: size, screens: screens)
        if settings.snapsToEdges, let screen = PanelPlacement.screen(for: frame, screens: screens) {
            // A locked panel stays where it is until it is unlocked.
            if settings.snapSpot == nil, !settings.isLocked {
                settings.snapSpot = .nearest(to: frame, screen: screen)
            }
            if let spot = settings.snapSpot { frame.origin = spot.origin(size: size, screen: screen) }
        }
        show(combined, at: frame)
    }

    private func columns(of blocks: [PanelBlock], setup: PanelSetup) -> [[PanelBlock]] {
        let theme = setup.theme
        let look = PanelMetrics(theme: theme, isSeparate: setup.arrangement.isSeparate)
        var place = window.frame
        if let saved = settings.panelTopLeft { place.origin = CGPoint(x: saved.x, y: saved.y - 100) }
        place.size = CGSize(width: theme.columnWidth, height: 100)
        let screen = PanelPlacement.screen(for: place, screens: screens)?.size ?? CGSize(width: 1e6, height: 1e6)
        let margins = 2 * PanelPlacement.margin
        return ColumnLayout.split(
            heights: blocks.map(look.height),
            spacing: look.blockSpacing,
            limit: screen.height - margins - look.outerHeight,
            atLeast: setup.arrangement.columns,
            atMost: max(1, Int((screen.width - margins - look.outerWidth + look.columnSpacing) / (look.columnWidth + look.columnSpacing)))
        )
        .map { $0.map { blocks[$0] } }
    }

    private func combinedDragEnded() {
        var frame = window.frame
        if settings.snapsToEdges, let screen = PanelPlacement.screen(for: frame, screens: screens) {
            let spot = SnapSpot.nearest(to: frame, screen: screen)
            settings.snapSpot = spot
            frame.origin = spot.origin(size: frame.size, screen: screen)
        }
        saveTopLeft(of: frame)
        // Snaps, brings it fully on screen, or fits it to a screen of another size.
        update()
    }

    private func saveTopLeft(of frame: CGRect) {
        settings.panelTopLeft = CGPoint(x: frame.minX, y: frame.maxY)
    }

    // MARK: Separate panels

    private func updateSeparate(_ blocks: [PanelBlock], _ setup: PanelSetup) {
        for id in separate.keys where !blocks.contains(where: { $0.id == id }) {
            separate.removeValue(forKey: id)?.hide()
        }
        var sizes: [String: CGSize] = [:]
        for block in blocks {
            let panel = separate[block.id] ?? PanelWindow { [weak self] in self?.dragEnded(block.id) }
            // Tests make the main window invisible, and this one must follow.
            panel.window.alphaValue = window.alphaValue
            separate[block.id] = panel
            sizes[block.id] = panel.setContent(
                PanelView(columns: [[block]], display: setup.display, theme: setup.theme, isSeparate: true), isAnimated: setup.isAnimated
            )
        }
        let places = places(of: blocks.map(\.id), sizes: sizes)
        placed = PanelLayout.arrange(sizes, places: places, overlaps: settings.panelOverlaps ?? [], screens: screens)
        for (id, frame) in placed { separate[id].map { show($0, at: frame) } }
    }

    /// The user's own layout. New panels get a place in it here.
    private func places(of ids: [String], sizes: [String: CGSize]) -> [String: CGRect] {
        var places: [String: CGRect] = [:]
        // Up to 1.1.0, the sizes weren't saved.
        var old: Set<String> = []
        for id in ids {
            guard let corner = settings.topLeft(of: id), let now = sizes[id] else { continue }
            let size = settings.placedSize(of: id)
            if size == nil { old.insert(id) }
            places[id] = CGRect(x: corner.x, y: corner.y - (size ?? now).height, width: (size ?? now).width, height: (size ?? now).height)
        }
        if !old.isEmpty {
            // Without snapping, whatever is too close may be meant that way.
            if settings.panelOverlaps == nil, !settings.snapsToEdges { settings.panelOverlaps = PanelLayout.closePairs(places) }
            let fixed = PanelLayout.arrange(sizes, places: places, overlaps: settings.panelOverlaps ?? [], screens: screens)
            for id in old {
                // A panel whose screen is missing goes back there later.
                if let place = places[id], let frame = fixed[id], screens.contains(where: { $0.intersects(place) }) { places[id] = frame }
                places[id].map { settings.setPlace($0, of: id) }
            }
        }
        if settings.panelOverlaps == nil { settings.panelOverlaps = [] }
        for id in ids where places[id] == nil {
            guard let size = sizes[id], let main = screens.first else { continue }
            let start = settings.panelTopLeft ?? CGPoint(x: main.maxX - PanelPlacement.margin - size.width, y: main.maxY - PanelPlacement.margin)
            var frame = CGRect(origin: PanelPlacement.origin(savedTopLeft: start, size: size, screens: screens), size: size)
            if let screen = PanelPlacement.screen(for: frame, screens: screens) {
                frame = PanelPlacement.free(frame, others: Array(places.values), screen: screen)
            }
            places[id] = frame
            settings.setPlace(frame, of: id)
        }
        return places
    }

    private func dragEnded(_ id: String) {
        guard let moved = separate[id]?.window.frame else { return }
        placed[id] = snap(moved, others: placed.filter { $0.key != id }.map(\.value))
        savePlaces(moved: id)
        update()
    }

    private func snapSeparate() {
        var snapped: [String: CGRect] = [:]
        for (id, frame) in placed.sorted(by: { ($1.value.maxY, $0.key) < ($0.value.maxY, $1.key) }) {
            snapped[id] = snap(frame, others: Array(snapped.values))
        }
        placed = snapped
        savePlaces()
    }

    /// What the user sees when dropping a panel is their layout from now on.
    private func savePlaces(moved: String? = nil) {
        for (id, frame) in placed {
            // A panel whose screen is missing goes back there later, unless it was just moved.
            if id != moved, let corner = settings.topLeft(of: id), let size = settings.placedSize(of: id),
               !screens.contains(where: { $0.intersects(CGRect(x: corner.x, y: corner.y - size.height, width: size.width, height: size.height)) }) { continue }
            settings.setPlace(frame, of: id)
        }
        settings.panelOverlaps = PanelLayout.closePairs(placed)
    }

    private func snap(_ frame: CGRect, others: [CGRect]) -> CGRect {
        guard let screen = PanelPlacement.screen(for: frame, screens: screens) else { return frame }
        return settings.snapsToEdges
            ? PanelPlacement.snapped(frame, others: others, screen: screen)
            : CGRect(origin: PanelPlacement.keepInside(frame, screen: screen), size: frame.size)
    }
}
