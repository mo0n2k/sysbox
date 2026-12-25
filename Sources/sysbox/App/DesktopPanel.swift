import AppKit
import SwiftUI

/// The borderless window on the desktop.
@MainActor
final class DesktopPanel {
    let window: NSPanel
    private let settings: Settings
    private let monitor: Monitor
    private let content: DraggableHostingView

    init(monitor: Monitor, settings: Settings) {
        self.monitor = monitor
        self.settings = settings
        content = DraggableHostingView(rootView: PanelView(monitor: monitor))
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
        content.onDragEnd = { [weak self] in self?.savePosition() }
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
        content.rootView = PanelView(monitor: monitor)
        content.layoutSubtreeIfNeeded()
        let size = content.fittingSize
        // The saved position is kept even when its screen is missing, so the panel
        // goes back there once the screen returns.
        let origin = PanelPlacement.origin(
            savedTopLeft: settings.panelTopLeft,
            size: size,
            screens: NSScreen.screens.map(\.visibleFrame)
        )
        window.setFrame(CGRect(origin: origin, size: size), display: true)
        window.orderFrontRegardless()
    }

    private func savePosition() {
        settings.panelTopLeft = CGPoint(x: window.frame.minX, y: window.frame.maxY)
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
