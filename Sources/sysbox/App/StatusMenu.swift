import AppKit

/// The menu bar icon and its menu.
@MainActor
final class StatusMenu: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let settings: Settings
    private let monitor: Monitor
    private let onChange: () -> Void

    init(settings: Settings, monitor: Monitor, onChange: @escaping () -> Void) {
        self.settings = settings
        self.monitor = monitor
        self.onChange = onChange
        super.init()
        item.button?.image = NSImage(systemSymbolName: "waveform.path.ecg", accessibilityDescription: "sysbox")
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        add("lock in place", #selector(toggleLock), on: settings.isLocked, to: menu)
        add("float on top", #selector(toggleFloat), on: settings.floatsOnTop, to: menu)
        menu.addItem(.separator())
        for (index, module) in monitor.modules.enumerated() {
            add(module.title, #selector(toggleModule), on: settings.isEnabled(module), to: menu).tag = index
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

    @objc private func toggleLock() {
        settings.isLocked.toggle()
        onChange()
    }

    @objc private func toggleFloat() {
        settings.floatsOnTop.toggle()
        onChange()
    }

    @objc private func toggleModule(_ sender: NSMenuItem) {
        let module = monitor.modules[sender.tag]
        monitor.setEnabled(!settings.isEnabled(module), for: module)
        onChange()
    }
}
