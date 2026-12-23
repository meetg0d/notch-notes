// swift-tools-version: 6.2
import PackageDescription

let swiftSettings: [SwiftSetting] = [.defaultIsolation(MainActor.self)]

let package = Package(
    name: "NotchNotes",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "NotchNotes", swiftSettings: swiftSettings),
        .testTarget(name: "NotchNotesTests", dependencies: ["NotchNotes"], swiftSettings: swiftSettings),
    ]
)
