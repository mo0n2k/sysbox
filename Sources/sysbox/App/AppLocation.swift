import AppKit
import Security
import Sparkle

/// Where the app runs from. A download that is opened without being moved first runs
/// from a hidden read-only copy ("app translocation"), where it can't be updated.
@MainActor
enum AppLocation {
    /// Checked once, because the app doesn't move while it runs. False when this isn't the packaged app.
    static let isTemporary = Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") != nil && isTemporary(
        Bundle.main.bundleURL,
        isReadOnly: (try? Bundle.main.bundleURL.resourceValues(forKeys: [.volumeIsReadOnlyKey]))?.volumeIsReadOnly ?? false
    )

    /// Any other folder is fine, also on another drive.
    nonisolated static func isTemporary(
        _ app: URL, isReadOnly: Bool,
        temporaryFolders: [URL] = [.downloadsDirectory, .temporaryDirectory, .trashDirectory]
    ) -> Bool {
        if isReadOnly || app.pathComponents.contains("AppTranslocation") { return true }
        let path = app.resolvingSymlinksInPath().path
        return temporaryFolders.contains { path.hasPrefix($0.resolvingSymlinksInPath().path + "/") }
    }

    enum Plan: Equatable {
        case copy
        /// An older sysbox is there.
        case replace(version: String)
        /// The same or a newer sysbox is there.
        case openExisting(version: String)
        /// Something else has that name.
        case blocked
    }

    nonisolated static func plan(for app: URL, to target: URL) -> Plan {
        guard FileManager.default.fileExists(atPath: target.path) else { return .copy }
        guard let ours = info(app), let theirs = info(target), ours.id == theirs.id else { return .blocked }
        let order = SUStandardVersionComparator.default.compareVersion(theirs.version, toVersion: ours.version)
        return order == .orderedAscending ? .replace(version: theirs.version) : .openExisting(version: theirs.version)
    }

    /// Puts a checked copy of `app` at `target`. Never asks for a password, and leaves `app` where it is.
    nonisolated static func copy(_ app: URL, to target: URL, replacing: Bool) throws {
        let files = FileManager.default
        let folder = try files.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: target, create: true)
        defer { try? files.removeItem(at: folder) }
        let copy = folder.appending(path: target.lastPathComponent)
        try files.copyItem(at: app, to: copy)
        // The user has already let macOS open this app. With the download mark, the copy
        // would run from a hidden place again. The signature check shows that it is unchanged.
        removeDownloadMark(copy)
        try checkSignature(copy)
        if replacing {
            _ = try files.replaceItemAt(target, withItemAt: copy)
        } else {
            // Fails if something appeared there in the meantime.
            try files.moveItem(at: copy, to: target)
        }
    }

    // MARK: Windows

    static func offerMove() {
        let app = Bundle.main.bundleURL
        let target = URL(filePath: "/Applications/sysbox.app")
        switch plan(for: app, to: target) {
        case .copy:
            let text = "It is running from a temporary place, such as Downloads. There it can't update itself or launch at login."
            if ask("sysbox belongs in Applications.", text, button: "Copy to Applications") { install(app, target, replacing: false) }
        case .replace(let version):
            let text = "You opened a newer one from a temporary place. Your settings stay."
            if ask("Replace sysbox \(version) in Applications?", text, button: "Replace") { install(app, target, replacing: true) }
        case .openExisting(let version):
            let text = "This one runs from a temporary place, such as Downloads, where it can't update itself."
            if ask("sysbox \(version) is already in Applications.", text, button: "Open That One") { open(target) }
        case .blocked:
            showByHand("Something else named sysbox is in Applications.")
        }
    }

    private static func install(_ app: URL, _ target: URL, replacing: Bool) {
        do {
            if replacing { others(at: target).forEach { $0.terminate() } }
            try copy(app, to: target, replacing: replacing)
            open(target)
        } catch {
            showByHand(error.localizedDescription)
        }
    }

    /// Starts the copy in Applications and quits this one.
    private static func open(_ target: URL) {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = others(at: target).isEmpty
        NSWorkspace.shared.openApplication(at: target, configuration: configuration) { _, error in
            let problem = error?.localizedDescription
            Task { @MainActor in
                if let problem { showByHand(problem) } else { NSApp.terminate(nil) }
            }
        }
    }

    private static func others(at target: URL) -> [NSRunningApplication] {
        NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "")
            .filter { $0 != .current && $0.bundleURL?.path == target.path }
    }

    private static func showByHand(_ problem: String) {
        let text = problem + "\n\nQuit sysbox, then drag it to the Applications folder in Finder and open it there."
        if ask("Please move sysbox yourself.", text, button: "Show Applications") {
            NSWorkspace.shared.open(URL(filePath: "/Applications"))
        }
    }

    private static func ask(_ title: String, _ text: String, button: String) -> Bool {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        alert.addButton(withTitle: button)
        alert.addButton(withTitle: "Not Now")
        NSApp.activate()
        return alert.runModal() == .alertFirstButtonReturn
    }

    // MARK: Files

    private nonisolated static func info(_ app: URL) -> (id: String, version: String)? {
        // Not Bundle, which remembers what it read before.
        guard let data = try? Data(contentsOf: app.appending(path: "Contents/Info.plist")),
              let info = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let id = info["CFBundleIdentifier"] as? String, let version = info["CFBundleVersion"] as? String else { return nil }
        return (id, version)
    }

    private nonisolated static func removeDownloadMark(_ app: URL) {
        let contents = FileManager.default.enumerator(at: app, includingPropertiesForKeys: nil)?.allObjects as? [URL] ?? []
        for file in [app] + contents { removexattr(file.path, "com.apple.quarantine", XATTR_NOFOLLOW) }
    }

    private nonisolated static func checkSignature(_ app: URL) throws {
        var code: SecStaticCode?
        var status = SecStaticCodeCreateWithPath(app as CFURL, [], &code)
        if let code {
            let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSCheckNestedCode | kSecCSStrictValidate)
            status = SecStaticCodeCheckValidity(code, flags, nil)
        }
        guard status == errSecSuccess else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
    }
}
