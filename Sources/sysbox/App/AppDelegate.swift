import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = Settings()
    private lazy var monitor = Monitor(modules: ModuleRegistry.makeAll(), settings: settings)
    private var panel: DesktopPanel?
    private var menu: StatusMenu?
    private var isDisplayAsleep = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        let panel = DesktopPanel(monitor: monitor, settings: settings)
        self.panel = panel
        menu = StatusMenu(settings: settings, monitor: monitor, panel: panel)
        updateMonitor()

        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(displaySlept), name: NSWorkspace.screensDidSleepNotification, object: nil)
        workspace.addObserver(self, selector: #selector(displayWoke), name: NSWorkspace.screensDidWakeNotification, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil
        )
        NotificationCenter.default.addObserver(
            self, selector: #selector(updateMonitor),
            name: NSWindow.didChangeOcclusionStateNotification, object: panel.window
        )
    }

    /// Nothing is read or drawn while the panel is fully covered or the display sleeps.
    @objc private func updateMonitor() {
        if panel?.window.occlusionState.contains(.visible) == true, !isDisplayAsleep {
            monitor.start()
        } else {
            monitor.stop()
        }
    }

    @objc private func displaySlept() {
        isDisplayAsleep = true
        updateMonitor()
    }

    @objc private func displayWoke() {
        isDisplayAsleep = false
        updateMonitor()
    }

    @objc private func screensChanged() { panel?.update() }
}
