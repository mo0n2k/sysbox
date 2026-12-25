// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "sysbox",
    platforms: [.macOS(.v15)],
    dependencies: [
        // Installs updates. The only dependency, because a wrong updater can break or endanger a Mac.
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.11.1"),
    ],
    targets: [
        .executableTarget(
            name: "sysbox", dependencies: [.product(name: "Sparkle", package: "Sparkle")], exclude: ["PrivateAPI/README.md"]
        ),
        .testTarget(name: "sysboxTests", dependencies: ["sysbox"]),
    ]
)
