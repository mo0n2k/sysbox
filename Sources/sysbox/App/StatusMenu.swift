import AppKit

/// The menu bar icon and its menu.
@MainActor
final class StatusMenu: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let settings: Settings
    private let customizer: Customizer
    private let panel: DesktopPanel
    private let updater: Updater?
    private let openCustomize: () -> Void

    init(settings: Settings, customizer: Customizer, panel: DesktopPanel, updater: Updater?, openCustomize: @escaping () -> Void) {
        self.settings = settings
        self.customizer = customizer
        self.openCustomize = openCustomize
        self.panel = panel
        self.updater = updater
        super.init()
        item.button?.image = NSImage(systemSymbolName: "waveform.path.ecg", accessibilityDescription: "sysbox")
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        updater?.onChange = { [weak self] in self?.showWaitingUpdate() }
    }

    private func showWaitingUpdate() {
        let version = updater?.waitingVersion
        item.button?.contentTintColor = version == nil ? nil : .controlAccentColor
        item.button?.toolTip = version.map { "sysbox \($0) is available" }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if let version = updater?.waitingVersion {
            add("update to \(version)…", #selector(checkForUpdates), on: false, to: menu)
            menu.addItem(.separator())
        }
        add("customize…", #selector(customize), on: false, to: menu)
        menu.addItem(.separator())
        add("lock in place", #selector(toggleLock), on: settings.isLocked, to: menu)
        add("snap to edges", #selector(toggleSnap), on: settings.snapsToEdges, to: menu)
        add("float on top", #selector(toggleFloat), on: settings.floatsOnTop, to: menu)
        add("animate", #selector(toggleAnimation), on: settings.isAnimated, to: menu)
        let refresh = NSMenuItem(title: "refresh every", action: nil, keyEquivalent: "")
        let choices = NSMenu()
        for seconds in Settings.refreshChoices {
            let title = seconds == 1 ? "1 second" : "\(seconds) seconds"
            add(title, #selector(setRefresh), on: seconds == settings.refreshSeconds, to: choices).tag = seconds
        }
        refresh.submenu = choices
        menu.addItem(refresh)
        menu.addItem(.separator())
        for (index, module) in customizer.modules.enumerated() {
            add(module.title, #selector(toggleModule), on: settings.isEnabled(module), to: menu).tag = index
        }
        menu.addItem(.separator())
        let login = LoginItem.state
        add(login == .needsApproval ? "launch at login (needs approval)" : "launch at login", #selector(toggleLogin), on: login == .on, to: menu)
        if let updater {
            let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "n/a"
            let updates = NSMenuItem(title: "updates", action: nil, keyEquivalent: "")
            let choices = NSMenu()
            choices.autoenablesItems = false
            choices.addItem(NSMenuItem(title: "sysbox \(version)", action: nil, keyEquivalent: ""))
            choices.items[0].isEnabled = false
            if AppLocation.isTemporary {
                choices.addItem(NSMenuItem(title: "can't update from this folder", action: nil, keyEquivalent: ""))
                choices.items[1].isEnabled = false
                add("copy to Applications…", #selector(moveApp), on: false, to: choices)
            } else {
                add("check for updates…", #selector(checkForUpdates), on: false, to: choices).isEnabled = updater.canCheck
                add("check once a day", #selector(toggleUpdateChecks), on: updater.checksAutomatically, to: choices)
            }
            updates.submenu = choices
            menu.addItem(updates)
        }
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "quit sysbox", action: #selector(NSApplication.terminate), keyEquivalent: "q"))
    }

    @discardableResult
    private func add(_ title: String, _ action: Selector, on: Bool, to menu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.state = on ? .on : .off
        menu.addItem(item)
        return item
    }

    @objc private func customize() { openCustomize() }

    @objc private func checkForUpdates() { updater?.check() }

    @objc private func moveApp() { AppLocation.offerMove() }

    @objc private func toggleUpdateChecks() { updater?.checksAutomatically.toggle() }

    @objc private func toggleLogin() { LoginItem.toggle() }

    @objc private func toggleLock() {
        settings.isLocked.toggle()
        panel.update()
    }

    @objc private func toggleSnap() {
        panel.setSnapping(!settings.snapsToEdges)
    }

    @objc private func toggleFloat() {
        settings.floatsOnTop.toggle()
        panel.update()
    }

    @objc private func toggleAnimation() { customizer.change { $0.isAnimated.toggle() } }

    @objc private func setRefresh(_ sender: NSMenuItem) {
        customizer.change { $0.refreshSeconds = sender.tag }
    }

    @objc private func toggleModule(_ sender: NSMenuItem) {
        let part = PanelPart(module: customizer.modules[sender.tag].id)
        customizer.setShown(part, !customizer.isShown(part))
    }
}
