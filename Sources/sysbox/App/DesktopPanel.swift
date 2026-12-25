import AppKit
import SwiftUI

/// The borderless window on the desktop.
@MainActor
final class DesktopPanel {
    let window: NSPanel
    private let settings: Settings
    private let monitor: Monitor
    private let content: DraggableHostingView
    private var heights: [String: CGFloat] = [:]

    init(monitor: Monitor, settings: Settings) {
        self.monitor = monitor
        self.settings = settings
        content = DraggableHostingView(rootView: PanelView(columns: []))
        content.sizingOptions = [.intrinsicContentSize]
        window = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        window.contentView = content
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        content.onDragEnd = { [weak self] in self?.dragEnded() }
        update()
    }

    /// Applies the settings. Also called when modules or screens change.
    func update() {
        // Between the desktop icons and normal windows, unless it floats.
        window.level = settings.floatsOnTop
            ? .floating
            : NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        window.ignoresMouseEvents = settings.isLocked

        guard !monitor.enabledModules.isEmpty else {
            window.orderOut(nil)
            return
        }
        content.rootView = PanelView(columns: columns())
        content.layoutSubtreeIfNeeded()
        let size = content.fittingSize
        // The saved position is kept even when its screen is missing, so the panel
        // goes back there once the screen returns.
        var frame = CGRect(origin: .zero, size: size)
        frame.origin = PanelPlacement.origin(
            savedTopLeft: settings.panelTopLeft,
            size: size,
            screens: screens
        )
        if settings.snapsToEdges, let screen = PanelPlacement.screen(for: frame, screens: screens) {
            // A locked panel stays where it is until it is unlocked.
            if settings.snapSpot == nil, !settings.isLocked {
                settings.snapSpot = .nearest(to: frame, screen: screen)
            }
            if let spot = settings.snapSpot { frame.origin = spot.origin(size: size, screen: screen) }
        }
        move(to: frame)
        window.orderFrontRegardless()
    }

    /// One column, or as many as it takes to fit on the panel's screen.
    private func columns() -> [[any StatModule]] {
        let modules = monitor.enabledModules
        let heights = modules.map(height)
        var place = window.frame
        if let saved = settings.panelTopLeft { place.origin = CGPoint(x: saved.x, y: saved.y - 100) }
        place.size = CGSize(width: Theme.columnWidth, height: 100)
        let screen = PanelPlacement.screen(for: place, screens: screens)
        let room = (screen?.height ?? .infinity) - 2 * (PanelPlacement.margin + Theme.padding)
        return ColumnLayout.split(heights: heights, spacing: Theme.moduleSpacing, limit: room)
            .map { $0.map { modules[$0] } }
    }

    /// Measured once per module, because elements have fixed heights. A measuring view
    /// keeps watching its module, so making new ones each time would add up.
    private func height(of module: any StatModule) -> CGFloat {
        if let known = heights[module.id] { return known }
        let height = autoreleasepool { NSHostingView(rootView: ModuleView(module: module)).fittingSize.height }
        heights[module.id] = height
        return height
    }

    func setSnapping(_ on: Bool) {
        if window.isVisible { saveTopLeft(of: window.frame) }
        settings.snapsToEdges = on
        settings.snapSpot = nil
        update()
    }

    private var screens: [CGRect] { NSScreen.screens.map(\.visibleFrame) }

    private func move(to frame: CGRect) {
        let glides = window.isVisible && window.frame.size == frame.size && window.frame != frame
            && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        guard glides else {
            window.setFrame(frame, display: true)
            return
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.18
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            window.animator().setFrame(frame, display: true)
        }
    }

    private func dragEnded() {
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
}

/// Moves its window when dragged anywhere, and reports only drags made by the user.
final class DraggableHostingView: NSHostingView<PanelView> {
    var onDragEnd: (() -> Void)?
    private var grabPoint: CGPoint?
    private var moved = false

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        super.hitTest(point) == nil ? nil : self
    }

    override func mouseDown(with event: NSEvent) {
        grabPoint = event.locationInWindow
        moved = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let window, let grabPoint else { return }
        let point = event.locationInWindow
        window.setFrameOrigin(CGPoint(
            x: window.frame.minX + point.x - grabPoint.x,
            y: window.frame.minY + point.y - grabPoint.y
        ))
        moved = true
    }

    override func mouseUp(with event: NSEvent) {
        if moved { onDragEnd?() }
        grabPoint = nil
        moved = false
    }
}
