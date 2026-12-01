// swift-tools-version: 6.4

import PackageDescription

let package = Package(
  name: "RocketQ",
  platforms: [
    .iOS(.v15),
    .macOS(.v12),
    .tvOS(.v15),
    .watchOS(.v9),
    .visionOS(.v1),
  ],
  products: [
    .library(name: "RocketQ", targets: ["RocketQ"])
  ],
  targets: [
    .target(
      name: "RocketQ",
      swiftSettings: [
        .enableUpcomingFeature("ExistentialAny"),
        .enableUpcomingFeature("MemberImportVisibility"),
      ]
    ),
    .testTarget(
      name: "RocketQTests",
      dependencies: ["RocketQ"],
      swiftSettings: [
        .enableUpcomingFeature("ExistentialAny"),
        .enableUpcomingFeature("MemberImportVisibility"),
      ]
    ),
  ]
)
