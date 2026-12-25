import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings: Settings
    private lazy var monitor = Monitor(modules: ModuleRegistry.makeAll(), settings: settings)
    private var panel: DesktopPanel?
    private var menu: StatusMenu?
    private var customizer: Customizer?
    private var customizeWindow: CustomizeWindow?
    private let coverCheck = CoverCheck()
    private var isDisplayAsleep = false
    private let motionPermit = MotionPermit()

    init(settings: Settings = Settings()) {
        self.settings = settings
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let panel = DesktopPanel(monitor: monitor, settings: settings)
        self.panel = panel
        let customizer = Customizer(monitor: monitor, settings: settings, panel: panel)
        self.customizer = customizer
        menu = StatusMenu(settings: settings, customizer: customizer, panel: panel, updater: Updater()) { [weak self] in
            self?.openCustomizeWindow()
        }
        motionPermit.onChange = { [weak self] in self?.updateMonitor() }
        updateMonitor()

        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(displaySlept), name: NSWorkspace.screensDidSleepNotification, object: nil)
        workspace.addObserver(self, selector: #selector(displayWoke), name: NSWorkspace.screensDidWakeNotification, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil
        )
        // Of every window: the panels, the customize window and the probes.
        NotificationCenter.default.addObserver(
            self, selector: #selector(updateMonitor), name: NSWindow.didChangeOcclusionStateNotification, object: nil
        )
        // After launching is done, because the window waits for an answer.
        if AppLocation.isTemporary { DispatchQueue.main.async { AppLocation.offerMove() } }
    }

    private func openCustomizeWindow() {
        guard let customizer else { return }
        if customizeWindow == nil {
            let window = CustomizeWindow(customizer: customizer)
            customizeWindow = window
            NotificationCenter.default.addObserver(
                self, selector: #selector(customizeWindowClosed), name: NSWindow.willCloseNotification, object: window
            )
        }
        NSApp.activate()
        customizeWindow?.makeKeyAndOrderFront(nil)
        updateMonitor()
    }

    @objc private func customizeWindowClosed() {
        customizeWindow = nil
        updateMonitor()
    }

    /// Nothing is read or drawn for panels that are fully covered, or while the display
    /// sleeps. The customize window's preview needs every module.
    @objc private func updateMonitor() {
        guard let panel else { return }
        guard !isDisplayAsleep else {
            panel.setMoving([])
            customizer?.motion.isOn = false
            return monitor.stop()
        }
        let windows = panel.windows
        let visible = coverCheck.visible(among: windows.map(\.window)) { [weak self] in self?.updateMonitor() }
        let isCustomizing = customizeWindow?.occlusionState.contains(.visible) == true
        panel.setMoving(motionPermit.isGiven ? visible : [])
        customizer?.motion.isOn = isCustomizing && motionPermit.isGiven
        if isCustomizing {
            monitor.start()
        } else {
            monitor.show(windows.reduce(into: []) { if visible.contains($1.window) { $0.formUnion($1.modules) } })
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
