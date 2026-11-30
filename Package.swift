// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "RocketQ",
    platforms: [
        .iOS(.v15),
        .macOS(.v12),
        .tvOS(.v15),
        .watchOS(.v8),
        .visionOS(.v1),
    ],
    products: [
        .library(name: "RocketQ", targets: ["RocketQ"]),
    ],
    dependencies: [],
    targets: [
        .target(
            name: "RocketQ",
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
        .testTarget(
            name: "RocketQTests",
            dependencies: ["RocketQ"],
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
    ]
)