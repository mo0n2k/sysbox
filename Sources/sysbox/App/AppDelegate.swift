import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = Settings()
    private lazy var monitor = Monitor(modules: ModuleRegistry.makeAll(), settings: settings)
    private var panel: DesktopPanel?
    private var menu: StatusMenu?
    private var customizer: Customizer?
    private var customizeWindow: CustomizeWindow?
    private var coverCheck: CoverCheck?
    private var isDisplayAsleep = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        let panel = DesktopPanel(monitor: monitor, settings: settings)
        self.panel = panel
        let customizer = Customizer(monitor: monitor, settings: settings, panel: panel)
        self.customizer = customizer
        menu = StatusMenu(settings: settings, customizer: customizer, panel: panel) { [weak self] in
            self?.openCustomizeWindow()
        }
        let coverCheck = CoverCheck(panel: panel.window)
        self.coverCheck = coverCheck
        updateMonitor()

        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(displaySlept), name: NSWorkspace.screensDidSleepNotification, object: nil)
        workspace.addObserver(self, selector: #selector(displayWoke), name: NSWorkspace.screensDidWakeNotification, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil
        )
        for window in [panel.window, coverCheck.probe] {
            NotificationCenter.default.addObserver(
                self, selector: #selector(updateMonitor),
                name: NSWindow.didChangeOcclusionStateNotification, object: window
            )
        }
    }

    private func openCustomizeWindow() {
        guard let customizer else { return }
        if customizeWindow == nil {
            let window = CustomizeWindow(customizer: customizer)
            customizeWindow = window
            for name in [NSWindow.willCloseNotification, NSWindow.didChangeOcclusionStateNotification] {
                NotificationCenter.default.addObserver(
                    self, selector: name == NSWindow.willCloseNotification ? #selector(customizeWindowClosed) : #selector(updateMonitor),
                    name: name, object: window
                )
            }
        }
        NSApp.activate()
        customizeWindow?.makeKeyAndOrderFront(nil)
        updateMonitor()
    }

    @objc private func customizeWindowClosed() {
        customizeWindow = nil
        updateMonitor()
    }

    /// Nothing is read or drawn while the panel is fully covered or the display sleeps,
    /// unless the customize window shows its preview.
    @objc private func updateMonitor() {
        let isCustomizing = customizeWindow?.occlusionState.contains(.visible) == true
        coverCheck?.watch(every: 2) { [weak self] in self?.updateMonitor() }
        if !isDisplayAsleep, isCustomizing || coverCheck?.isPanelVisible() == true {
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
