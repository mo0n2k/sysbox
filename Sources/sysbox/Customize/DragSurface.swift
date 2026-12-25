import AppKit
import SwiftUI

/// Handles clicks and drags for whatever lies under it. SwiftUI's gestures can't be
/// tested with simulated events, and they mix up clicks and drags on buttons.
struct DragSurface: NSViewRepresentable {
    let customizer: Customizer
    let isPanel: Bool
    /// The part at a point in the customize window.
    let part: @MainActor (CGPoint) -> PanelPart?
    let click: @MainActor (PanelPart?) -> Void

    func makeNSView(context: Context) -> DragSurfaceView { DragSurfaceView(surface: self) }
    func updateNSView(_ view: DragSurfaceView, context: Context) { view.surface = self }
}

final class DragSurfaceView: NSView {
    var surface: DragSurface
    private var start: (point: CGPoint, part: PanelPart?)?
    private var isDragging = false

    init(surface: DragSurface) {
        self.surface = surface
        super.init(frame: .zero)
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// The hosting view fills the window and is flipped, so this matches `CustomizeView.space`.
    private func point(_ event: NSEvent) -> CGPoint {
        window?.contentView?.convert(event.locationInWindow, from: nil) ?? .zero
    }

    override func mouseDown(with event: NSEvent) {
        let point = point(event)
        start = (point, surface.part(point))
        isDragging = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start, let part = start.part else { return }
        let point = point(event)
        if !isDragging, hypot(point.x - start.point.x, point.y - start.point.y) < 4 { return }
        isDragging = true
        surface.customizer.dragged(part, to: point, fromPanel: surface.isPanel)
    }

    override func mouseUp(with event: NSEvent) {
        if isDragging {
            surface.customizer.dropped()
        } else if let start {
            surface.click(start.part)
        }
        start = nil
        isDragging = false
    }
}
