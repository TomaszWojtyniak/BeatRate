// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "ArtistDetails",
    defaultLocalization: "en",
    platforms: [.iOS(.v27), .macOS(.v27)],
    products: [
        // The artist screen as a view model: builds and tests on macOS, drives the CLI.
        .library(name: "ArtistDetails", targets: ["ArtistDetails"]),
        // The SwiftUI views; every file sits in `#if os(iOS)`.
        .library(name: "ArtistDetailsUI", targets: ["ArtistDetailsUI"]),
    ],
    dependencies: [
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/IntrospectionKit"),
        .package(path: "../../Core/Models"),
        .package(path: "../../Domain/ArtistUseCase"),
    ],
    targets: [
        .target(
            name: "ArtistDetails",
            dependencies: ["Analytics", "IntrospectionKit", "Models", "ArtistUseCase"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .target(
            name: "ArtistDetailsUI",
            dependencies: [
                "ArtistDetails",
                .product(name: "CoreUI", package: "CoreUI", condition: .when(platforms: [.iOS])),
            ],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(
            name: "ArtistDetailsTests",
            dependencies: ["ArtistDetails", "IntrospectionKit"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
    ]
)
