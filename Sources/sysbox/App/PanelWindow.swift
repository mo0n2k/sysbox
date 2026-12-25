import AppKit
import SwiftUI

/// One borderless window on the desktop.
@MainActor
final class PanelWindow {
    let window: NSPanel
    private let content: DraggableHostingView

    init(onDragEnd: @escaping () -> Void) {
        content = DraggableHostingView(rootView: PanelView())
        content.sizingOptions = [.intrinsicContentSize]
        window = NSPanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
        )
        window.contentView = content
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        content.onDragEnd = onDragEnd
    }

    /// Returns the size the window needs.
    func setContent(_ view: PanelView) -> CGSize {
        content.rootView = view
        content.layoutSubtreeIfNeeded()
        return content.fittingSize
    }

    func move(to frame: CGRect) {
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

    func hide() { window.orderOut(nil) }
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
