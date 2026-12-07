// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "ShutAwake",
    platforms: [.macOS(.v13)],
    targets: [
        // Pure parsing / policy logic — no AppKit, unit-tested.
        .target(name: "ShutAwakeCore"),
        // The menu bar app itself.
        .executableTarget(name: "ShutAwake", dependencies: ["ShutAwakeCore"]),
        .testTarget(name: "ShutAwakeCoreTests", dependencies: ["ShutAwakeCore"]),
    ]
)
