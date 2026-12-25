import AppKit
import ServiceManagement

/// "Launch at login". macOS keeps the setting, so the menu always shows its real state.
@MainActor
enum LoginItem {
    enum State: Equatable {
        case on, off, needsApproval

        init(_ status: SMAppService.Status) {
            self = switch status {
            case .enabled: .on
            case .requiresApproval: .needsApproval
            default: .off
            }
        }
    }

    static var state: State { State(SMAppService.mainApp.status) }

    static func toggle() {
        // macOS would look for the app in a place that goes away. Turning it off still works.
        if AppLocation.isTemporary, state != .on { return AppLocation.offerMove() }
        let service = SMAppService.mainApp
        if state == .needsApproval { return askForApproval() }
        do {
            if state == .on { try service.unregister() } else { try service.register() }
        } catch {
            // Registering also fails when the user has turned sysbox off in System Settings.
            if state != .needsApproval { return show("macOS couldn't change this.", error.localizedDescription, button: nil) }
        }
        if state == .needsApproval { askForApproval() }
    }

    private static func askForApproval() {
        show(
            "macOS needs your approval first.",
            "In System Settings, go to General, then Login Items & Extensions, and turn on sysbox.",
            button: "Open System Settings"
        )
    }

    private static func show(_ title: String, _ text: String, button: String?) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        if let button { alert.addButton(withTitle: button) }
        alert.addButton(withTitle: button == nil ? "OK" : "Not Now")
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn, button != nil { SMAppService.openSystemSettingsLoginItems() }
    }
}
