// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "AlbumDetails",
    defaultLocalization: "en",
    platforms: [.iOS(.v27), .macOS(.v27)],
    products: [
        // The album screen as a view model: builds and tests on macOS, drives the CLI.
        .library(name: "AlbumDetails", targets: ["AlbumDetails"]),
        // The SwiftUI views; every file sits in `#if os(iOS)`.
        .library(name: "AlbumDetailsUI", targets: ["AlbumDetailsUI"]),
    ],
    dependencies: [
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Core/CoreApp"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/IntrospectionKit"),
        .package(path: "../../Core/Models"),
        .package(path: "../../Domain/HomeUseCases"),
    ],
    targets: [
        .target(
            name: "AlbumDetails",
            dependencies: ["Analytics", "CoreApp", "IntrospectionKit", "Models", "HomeUseCases"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .target(
            name: "AlbumDetailsUI",
            dependencies: [
                "AlbumDetails",
                .product(name: "CoreUI", package: "CoreUI", condition: .when(platforms: [.iOS])),
            ],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(
            name: "AlbumDetailsTests",
            dependencies: ["AlbumDetails", "IntrospectionKit"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
    ]
)
