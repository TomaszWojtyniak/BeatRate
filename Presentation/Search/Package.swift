// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "Search",
    defaultLocalization: "en",
    platforms: [.iOS(.v27), .macOS(.v27)],
    products: [
        // Search as a view model: builds and tests on macOS, drives the CLI.
        .library(name: "Search", targets: ["Search"]),
        // The SwiftUI views; every file sits in `#if os(iOS)`.
        .library(name: "SearchUI", targets: ["SearchUI"]),
    ],
    dependencies: [
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/IntrospectionKit"),
        .package(path: "../../Core/Models"),
        .package(path: "../../Domain/SearchUse"),
    ],
    targets: [
        .target(
            name: "Search",
            dependencies: ["Analytics", "IntrospectionKit", "Models", "SearchUse"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .target(
            name: "SearchUI",
            dependencies: [
                "Search",
                .product(name: "CoreUI", package: "CoreUI", condition: .when(platforms: [.iOS])),
            ],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(
            name: "SearchTests",
            dependencies: ["Search", "IntrospectionKit"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
    ]
)
