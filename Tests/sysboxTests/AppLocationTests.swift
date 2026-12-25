import Foundation
import Testing
@testable import sysbox

@Suite struct AppLocationTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: "sysbox-location-\(UUID().uuidString)")

    @Test(arguments: [
        ("/private/var/folders/ab/cd/T/AppTranslocation/1234/d/sysbox.app", false, true),
        ("/Users/someone/Downloads/sysbox.app", false, true),
        ("/Users/someone/Downloads/new/sysbox.app", false, true),
        ("/Volumes/Disk Image/sysbox.app", true, true),
        ("/Applications/sysbox.app", false, false),
        ("/Users/someone/Applications/sysbox.app", false, false),
        ("/Users/someone/Downloads2/sysbox.app", false, false),
        ("/Volumes/My SSD/Apps/sysbox.app", false, false),
    ])
    func onlyTemporaryPlacesCount(path: String, isReadOnly: Bool, expected: Bool) {
        let downloads = [URL(filePath: "/Users/someone/Downloads")]
        #expect(AppLocation.isTemporary(URL(filePath: path), isReadOnly: isReadOnly, temporaryFolders: downloads) == expected)
    }

    @Test func thePlanDependsOnWhatIsThere() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let app = try makeApp("new", version: "1.2.0")
        #expect(AppLocation.plan(for: app, to: folder.appending(path: "nothing.app")) == .copy)
        #expect(AppLocation.plan(for: app, to: try makeApp("old", version: "1.1.0")) == .replace(version: "1.1.0"))
        #expect(AppLocation.plan(for: app, to: try makeApp("same", version: "1.2.0")) == .openExisting(version: "1.2.0"))
        #expect(AppLocation.plan(for: app, to: try makeApp("newer", version: "1.10.0")) == .openExisting(version: "1.10.0"))
        #expect(AppLocation.plan(for: app, to: try makeApp("other", version: "1.0.0", id: "com.example.other")) == .blocked)
        let empty = folder.appending(path: "empty.app")
        try FileManager.default.createDirectory(at: empty, withIntermediateDirectories: true)
        #expect(AppLocation.plan(for: app, to: empty) == .blocked)
    }

    @Test func theCopyRunsWithoutTheDownloadMark() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let app = try makeApp("download", version: "1.2.0")
        let target = folder.appending(path: "Applications/sysbox.app")
        try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        try AppLocation.copy(app, to: target, replacing: false)
        #expect(!hasMark(target) && !hasMark(target.appending(path: "Contents/MacOS/test")))
        #expect(hasMark(app))
        // Not over something that is already there, unless it was agreed.
        #expect(throws: (any Error).self) { try AppLocation.copy(app, to: target, replacing: false) }
        let newer = try makeApp("newer", version: "1.3.0")
        try AppLocation.copy(newer, to: target, replacing: true)
        #expect(AppLocation.plan(for: newer, to: target) == .openExisting(version: "1.3.0"))
    }

    @Test func aChangedAppIsNotCopied() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let app = try makeApp("changed", version: "1.2.0")
        let old = try makeApp("installed", version: "1.1.0")
        try Data("changed".utf8).write(to: app.appending(path: "Contents/Resources/file"))
        #expect(throws: (any Error).self) { try AppLocation.copy(app, to: old, replacing: true) }
        #expect(AppLocation.plan(for: app, to: old) == .replace(version: "1.1.0"))
        let target = folder.appending(path: "target.app")
        #expect(throws: (any Error).self) { try AppLocation.copy(app, to: target, replacing: false) }
        #expect(!FileManager.default.fileExists(atPath: target.path))
    }

    /// A signed app with the mark of a download.
    private func makeApp(_ name: String, version: String, id: String = "io.github.mo0n2k.sysbox.test") throws -> URL {
        let app = folder.appending(path: name + ".app"), contents = app.appending(path: "Contents")
        for part in ["MacOS", "Resources"] {
            try FileManager.default.createDirectory(at: contents.appending(path: part), withIntermediateDirectories: true)
        }
        let info = ["CFBundleIdentifier": id, "CFBundleVersion": version, "CFBundleExecutable": "test", "CFBundlePackageType": "APPL"]
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0).write(to: contents.appending(path: "Info.plist"))
        try Data("file".utf8).write(to: contents.appending(path: "Resources/file"))
        try FileManager.default.copyItem(atPath: "/usr/bin/true", toPath: contents.appending(path: "MacOS/test").path)
        let codesign = try Process.run(URL(filePath: "/usr/bin/codesign"), arguments: ["--force", "--sign", "-", app.path])
        codesign.waitUntilExit()
        try #require(codesign.terminationStatus == 0)
        for file in [app, contents.appending(path: "MacOS/test")] {
            let mark = Array("0083;00000000;Safari;".utf8)
            try #require(setxattr(file.path, "com.apple.quarantine", mark, mark.count, 0, 0) == 0)
        }
        return app
    }

    private func hasMark(_ file: URL) -> Bool { getxattr(file.path, "com.apple.quarantine", nil, 0, 0, 0) >= 0 }
}
