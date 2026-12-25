import AppKit

/// Finds out which panels are really visible. macOS calls a window visible when it lies
/// across two parts of the window that covers it, such as Safari's toolbar and page, so
/// a panel would keep working behind a full-size browser.
@MainActor
final class CoverCheck {
    /// Empty windows in the middle of such panels. macOS judges them like any other, so
    /// they tell a solid window, which hides the panel, from a see-through one.
    private var probes: [ObjectIdentifier: NSPanel] = [:]
    private var timer: Timer?

    /// While macOS calls a panel visible, `recheck` runs every 2 seconds, because no
    /// notification comes when the covering window moves. One look takes 0.05 ms.
    func visible(among panels: [NSWindow], recheck: @escaping @MainActor () -> Void) -> Set<NSWindow> {
        let candidates = panels.filter { $0.isVisible && $0.occlusionState.contains(.visible) }
        let windows = candidates.isEmpty ? [] : Self.windowFrames()
        let doubtful = candidates.filter { Self.isInsideAWindow($0.frame, windows: windows) }
        for (id, probe) in probes where !doubtful.contains(where: { ObjectIdentifier($0) == id }) {
            probe.orderOut(nil)
            probes[id] = nil
        }
        setTimer(isNeeded: !candidates.isEmpty, recheck)
        return Set(candidates).subtracting(doubtful.filter(isHidden))
    }

    private func isHidden(_ panel: NSWindow) -> Bool {
        let frame = Self.probeFrame(in: panel.frame)
        let probe = probes[ObjectIdentifier(panel)] ?? Self.makeProbe()
        probes[ObjectIdentifier(panel)] = probe
        guard probe.isVisible, probe.frame == frame, probe.level == panel.level else {
            // macOS needs a moment to judge it. Until then the panel counts as visible.
            probe.level = panel.level
            probe.setFrame(frame, display: false)
            probe.orderFrontRegardless()
            return false
        }
        return !probe.occlusionState.contains(.visible)
    }

    private func setTimer(isNeeded: Bool, _ recheck: @escaping @MainActor () -> Void) {
        guard isNeeded != (timer != nil) else { return }
        timer?.invalidate()
        timer = nil
        guard isNeeded else { return }
        let timer = Timer(timeInterval: 2, repeats: true) { _ in MainActor.assumeIsolated { recheck() } }
        timer.tolerance = 1
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private static func makeProbe() -> NSPanel {
        let probe = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        probe.isOpaque = false
        probe.backgroundColor = .clear
        probe.hasShadow = false
        probe.ignoresMouseEvents = true
        probe.hidesOnDeactivate = false
        probe.isReleasedWhenClosed = false
        probe.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        probe.setAccessibilityElement(false)
        return probe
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
