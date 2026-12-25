import AppKit
import SwiftUI

/// One borderless window on the desktop, exactly as large as the panel looks.
@MainActor
final class PanelWindow {
    let window: NSPanel
    /// Behind the panel, for glow and shadow around it. Clicks go through it.
    private(set) var halo: NSPanel?
    private var haloView: PanelHalo?
    private let content: DraggableHostingView

    init(onDragEnd: @escaping () -> Void) {
        content = DraggableHostingView(rootView: PanelView())
        content.sizingOptions = [.intrinsicContentSize]
        window = Self.makeWindow(content)
        content.onDragEnd = onDragEnd
    }

    private static func makeWindow(_ content: NSView) -> NSPanel {
        let window = NSPanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
        )
        window.contentView = content
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        return window
    }

    /// Returns the size the window needs.
    func setContent(_ view: PanelView) -> CGSize {
        content.rootView = view
        content.layoutSubtreeIfNeeded()
        return content.fittingSize
    }

    /// Puts the panel on the desktop.
    func show(at frame: CGRect) {
        move(to: frame)
        window.orderFrontRegardless()
        updateHalo(frame)
    }

    private func updateHalo(_ frame: CGRect) {
        let panel = content.rootView
        let room = panel.theme.haloRoom
        guard room > 0 else { return removeHalo() }
        let title = panel.isSeparate ? panel.columns.first?.first?.title : nil
        let view = PanelHalo(theme: panel.theme, title: title ?? PanelView.name, size: frame.size)
        let halo = halo ?? Self.makeWindow(NSHostingView(rootView: view))
        if view != haloView { (halo.contentView as? NSHostingView<PanelHalo>)?.rootView = view }
        haloView = view
        halo.ignoresMouseEvents = true
        halo.setAccessibilityElement(false)
        halo.alphaValue = window.alphaValue
        halo.level = window.level
        // The panel may still be gliding. As its child, the halo follows it.
        halo.setFrame(window.frame.insetBy(dx: -room, dy: -room), display: true)
        if self.halo == nil { window.addChildWindow(halo, ordered: .below) }
        self.halo = halo
    }

    private func removeHalo() {
        guard let halo else { return }
        window.removeChildWindow(halo)
        halo.orderOut(nil)
        self.halo = nil
        haloView = nil
    }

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

    func hide() {
        removeHalo()
        window.orderOut(nil)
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
