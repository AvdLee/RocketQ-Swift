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
    dependencies: [
        .package(url: "https://github.com/RevenueCat/purchases-ios.git", from: "5.0.0"),
    ],
    targets: [
        .target(
            name: "RocketSales",
            dependencies: [
                .product(name: "RevenueCat", package: "purchases-ios"),
            ],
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