import AppKit
import UniformTypeIdentifiers

extension Customizer {
    /// Saves the current look. A saved theme with the same name is replaced.
    func saveTheme() {
        guard let name = NamedTheme.cleanName(themeName) else { return }
        guard !NamedTheme.builtIn.contains(where: { $0.name == name }) else {
            themeMessage = "“\(name)” is built in. Please pick another name."
            return
        }
        keep(NamedTheme(name: name, theme: setup.theme, animation: setup.isAnimated))
        themeName = ""
        themeMessage = "Saved “\(name)”. Right-click it to delete it."
    }

    /// Animation goes with the theme, and can be switched on or off afterwards.
    func pick(_ named: NamedTheme) {
        change {
            $0.theme = named.theme
            $0.isAnimated = named.isAnimated
        }
    }

    func deleteTheme(_ name: String) {
        savedThemes.removeAll { $0.name == name }
        themeMessage = nil
    }

    func importTheme() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        show(panel) { [weak self] file in self?.importTheme(from: file) }
    }

    /// Adds the theme and shows it. A bad file changes nothing.
    func importTheme(from file: URL) {
        do throws(ThemeFile.Problem) {
            var new = try ThemeFile.read(file)
            // Never replaces a theme that is already here.
            let taken = Set((NamedTheme.builtIn + savedThemes).map(\.name))
            let name = new.name
            var number = 2
            while taken.contains(new.name) {
                new.name = "\(name.prefix(36)) \(number)"
                number += 1
            }
            keep(new)
            pick(new)
            themeMessage = "Imported “\(new.name)”."
        } catch {
            themeMessage = error.message
        }
    }

    func exportTheme() {
        let named = (NamedTheme.builtIn + savedThemes).first { $0.theme == setup.theme }
        let theme = NamedTheme(name: named?.name ?? NamedTheme.cleanName(themeName) ?? "my theme", theme: setup.theme, animation: setup.isAnimated)
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = theme.name.replacing("/", with: "-") + ".json"
        show(panel) { [weak self] file in
            do {
                try ThemeFile.data(for: theme).write(to: file, options: .atomic)
                self?.themeMessage = "Exported “\(theme.name)”."
            } catch {
                self?.themeMessage = "The theme couldn't be exported there."
            }
        }
    }

    private func keep(_ theme: NamedTheme) {
        savedThemes.removeAll { $0.name == theme.name }
        savedThemes.append(theme)
    }

    private func show(_ panel: NSSavePanel, then action: @escaping (URL) -> Void) {
        let finish = { (response: NSApplication.ModalResponse) in
            if response == .OK, let file = panel.url { action(file) }
        }
        if let window = NSApp.keyWindow {
            panel.beginSheetModal(for: window, completionHandler: finish)
        } else {
            finish(panel.runModal())
        }
    }
}
