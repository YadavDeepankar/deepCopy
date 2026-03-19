// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "AdvanceCopy",
    platforms: [
        .macOS(.v13)
    ],
    dependencies: [
        .package(url: "https://github.com/soffes/HotKey", from: "0.2.1")
    ],
    targets: [
        .executableTarget(
            name: "AdvanceCopy",
            dependencies: ["HotKey"],
            path: "Sources/AdvanceCopy"
        )
    ]
)
