import AppKit
import SwiftUI

/// The customize window. It exists only while it is open, so it costs nothing afterwards.
final class CustomizeWindow: NSWindow {
    private let customizer: Customizer

    init(customizer: Customizer) {
        self.customizer = customizer
        let screen = NSScreen.main?.visibleFrame.size ?? CGSize(width: 1200, height: 800)
        super.init(
            contentRect: CGRect(x: 0, y: 0, width: min(980, screen.width - 40), height: min(880, screen.height - 60)),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        title = "customize sysbox"
        appearance = NSAppearance(named: .darkAqua)
        isReleasedWhenClosed = false
        contentMinSize = CGSize(width: 720, height: 480)
        let view = NSHostingView(rootView: CustomizeView(customizer: customizer))
        view.sizingOptions = []
        contentView = view
        center()
    }

    /// Keys that no control has used.
    override func keyDown(with event: NSEvent) {
        switch event.specialKey {
        case .upArrow, .leftArrow: customizer.select(step: -1)
        case .downArrow, .rightArrow: customizer.select(step: 1)
        case .delete, .deleteForward, .backspace: customizer.removeSelection()
        default: super.keyDown(with: event)
        }
    }

    override func cancelOperation(_ sender: Any?) {
        customizer.cancelDrag()
        customizer.selection = nil
    }

    /// The app has no menu bar of its own to provide these.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection([.command, .shift, .option, .control])
        switch (event.charactersIgnoringModifiers?.lowercased(), event.specialKey, modifiers) {
        case ("w", _, .command): performClose(nil)
        case ("z", _, .command): customizer.undo()
        case ("z", _, [.command, .shift]): customizer.redo()
        case (_, .upArrow, .command): customizer.moveSelection(by: -1)
        case (_, .downArrow, .command): customizer.moveSelection(by: 1)
        default: return super.performKeyEquivalent(with: event)
        }
        return true
    }

    override func close() {
        super.close()
        // Lets go of the views even if something still holds the window.
        contentView = nil
        customizer.cancelDrag()
        customizer.selection = nil
        customizer.frames = [:]
    }
}
