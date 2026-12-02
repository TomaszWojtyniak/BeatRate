// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "Account",
    defaultLocalization: "en",
    platforms: [.iOS(.v27), .macOS(.v27)],
    products: [
        // Account as view models: builds and tests on macOS, drives the CLI.
        .library(name: "Account", targets: ["Account"]),
        // The SwiftUI views; every file sits in `#if os(iOS)`.
        .library(name: "AccountUI", targets: ["AccountUI"]),
    ],
    dependencies: [
        .package(path: "../../Domain/Composition"),
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Presentation/Settings"),
        .package(path: "../../Core/Models"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/CoreApp"),
        .package(path: "../../Core/IntrospectionKit"),
        .package(path: "../../Domain/LoginUseCases"),
        .package(path: "../../Domain/AccountUseCases"),
        .package(path: "../../Domain/SearchUse"),
    ],
    targets: [
        .target(
            name: "Account",
            // ponytail: Composition only for the interim FavoritesManagerModel's defaults; gone in 5.5.
            dependencies: ["Composition", "Analytics", "Models", "CoreApp", "IntrospectionKit", "LoginUseCases",
                           "AccountUseCases", "SearchUse"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .target(
            name: "AccountUI",
            dependencies: [
                "Account",
                .product(name: "CoreUI", package: "CoreUI", condition: .when(platforms: [.iOS])),
                .product(name: "Settings", package: "Settings", condition: .when(platforms: [.iOS])),
            ],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(
            name: "AccountTests",
            dependencies: ["Account", "IntrospectionKit"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
    ]
)
