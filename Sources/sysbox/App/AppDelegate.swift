import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = Settings()
    private lazy var monitor = Monitor(modules: ModuleRegistry.makeAll(), settings: settings)
    private var panel: DesktopPanel?
    private var menu: StatusMenu?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let panel = DesktopPanel(monitor: monitor, settings: settings)
        self.panel = panel
        menu = StatusMenu(settings: settings, monitor: monitor) { panel.update() }
        monitor.start()

        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(displaySlept), name: NSWorkspace.screensDidSleepNotification, object: nil)
        workspace.addObserver(self, selector: #selector(displayWoke), name: NSWorkspace.screensDidWakeNotification, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil
        )
    }

    @objc private func displaySlept() { monitor.stop() }
    @objc private func displayWoke() { monitor.restart() }
    @objc private func screensChanged() { panel?.update() }
}
