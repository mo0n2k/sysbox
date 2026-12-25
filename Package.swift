// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "sysbox",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(name: "sysbox", exclude: ["PrivateAPI/README.md"]),
        .testTarget(name: "sysboxTests", dependencies: ["sysbox"]),
    ]
)
