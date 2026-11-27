// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "RocketSales",
    platforms: [
        .iOS(.v15),
        .macOS(.v12),
        .tvOS(.v15),
        .watchOS(.v8),
        .visionOS(.v1),
    ],
    products: [
        .library(name: "RocketSales", targets: ["RocketSales"]),
    ],
    dependencies: [],
    targets: [
        .target(
            name: "RocketSales",
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
        .testTarget(
            name: "RocketSalesTests",
            dependencies: ["RocketSales"],
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
    ]
)