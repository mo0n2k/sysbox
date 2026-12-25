import AppKit

/// Finds out whether the panel is really visible. macOS calls a window visible when it
/// lies across two parts of the window that covers it, such as Safari's toolbar and page,
/// so the panel would keep working behind a full-size browser.
@MainActor
final class CoverCheck {
    private let panel: NSWindow
    /// An empty window in the middle of the panel. macOS judges it like any other, so it
    /// tells a solid window, which hides the panel, from a see-through one.
    let probe: NSPanel
    private var timer: Timer?

    init(panel: NSWindow) {
        self.panel = panel
        probe = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        probe.isOpaque = false
        probe.backgroundColor = .clear
        probe.hasShadow = false
        probe.ignoresMouseEvents = true
        probe.hidesOnDeactivate = false
        probe.isReleasedWhenClosed = false
        probe.collectionBehavior = panel.collectionBehavior
        probe.setAccessibilityElement(false)
    }

    func isPanelVisible() -> Bool {
        guard panel.isVisible, panel.occlusionState.contains(.visible) else { return false }
        let frame = Self.probeFrame(in: panel.frame)
        if probe.frame != frame || probe.level != panel.level || !probe.isVisible {
            probe.level = panel.level
            probe.setFrame(frame, display: false)
            probe.orderFrontRegardless()
            return true
        }
        return probe.occlusionState.contains(.visible) || !Self.isInsideAWindow(panel.frame, windows: Self.windowFrames())
    }

    /// Checks again now and then while macOS calls the panel visible, because no
    /// notification comes when the covering window moves. One look takes 0.05 ms.
    func watch(every seconds: TimeInterval, _ action: @escaping @MainActor () -> Void) {
        let isNeeded = panel.isVisible && panel.occlusionState.contains(.visible)
        guard isNeeded != (timer != nil) else { return }
        timer?.invalidate()
        timer = nil
        guard isNeeded else { return }
        let timer = Timer(timeInterval: seconds, repeats: true) { _ in MainActor.assumeIsolated { action() } }
        timer.tolerance = seconds * 0.5
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    static func probeFrame(in panel: CGRect) -> CGRect {
        let frame = panel.insetBy(dx: 0, dy: min(60, panel.height / 4))
        return CGRect(x: frame.minX.rounded(), y: frame.minY.rounded(), width: frame.width.rounded(), height: frame.height.rounded())
    }

    /// Whether one window alone reaches past the panel on every side.
    static func isInsideAWindow(_ panel: CGRect, windows: [CGRect]) -> Bool {
        windows.contains { $0.contains(panel) }
    }

    /// Normal, fully opaque windows of other apps on this Space, with y pointing up.
    private static func windowFrames() -> [CGRect] {
        guard let screen = NSScreen.screens.first?.frame,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[CFString: Any]]
        else { return [] }
        return list.compactMap { window in
            guard window[kCGWindowLayer] as? Int == 0, window[kCGWindowAlpha] as? Double == 1,
                  let bounds = window[kCGWindowBounds] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: bounds) else { return nil }
            return CGRect(x: frame.minX, y: screen.maxY - frame.maxY, width: frame.width, height: frame.height)
        }
    }
}
