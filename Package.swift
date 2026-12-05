// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "LidAwake",
    platforms: [.macOS(.v13)],
    targets: [
        // Pure parsing / policy logic — no AppKit, unit-tested.
        .target(name: "LidAwakeCore"),
        // The menu bar app itself.
        .executableTarget(name: "LidAwake", dependencies: ["LidAwakeCore"]),
        .testTarget(name: "LidAwakeCoreTests", dependencies: ["LidAwakeCore"]),
    ]
)
