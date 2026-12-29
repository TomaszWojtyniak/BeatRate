// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "Home",
    defaultLocalization: "en",
    platforms: [.iOS(.v27), .macOS(.v27)],
    products: [
        // The feed as a view model: builds and tests on macOS, drives the CLI.
        .library(name: "Home", targets: ["Home"]),
        // The SwiftUI views; every file sits in `#if !LOGIC_ONLY`, so `./test` leaves them out.
        .library(name: "HomeUI", targets: ["HomeUI"]),
    ],
    dependencies: [
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Core/CoreApp"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/IntrospectionKit"),
        .package(path: "../../Core/Models"),
        .package(path: "../../Domain/AccountUseCases"),
        .package(path: "../../Domain/HomeUseCases"),
    ],
    targets: [
        .target(
            name: "Home",
            dependencies: ["Analytics", "CoreApp", "IntrospectionKit", "Models", "AccountUseCases", "HomeUseCases"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .target(
            name: "HomeUI",
            dependencies: [
                "Home",
                .product(name: "CoreUI", package: "CoreUI"),
            ],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(
            name: "HomeTests",
            dependencies: ["Home", "IntrospectionKit"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
    ]
)
