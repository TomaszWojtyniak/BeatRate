// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "Login",
    defaultLocalization: "en",
    platforms: [.iOS(.v27), .macOS(.v27)],
    products: [
        // The sign-in prompt as a view model: builds and tests on macOS, drives the CLI.
        .library(name: "Login", targets: ["Login"]),
        // The SwiftUI views; every file sits in `#if os(iOS)`.
        .library(name: "LoginUI", targets: ["LoginUI"]),
    ],
    dependencies: [
        .package(path: "../../Domain/LoginUseCases"),
        .package(path: "../../Data/Services/FirebaseService"),
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Core/CoreApp"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/IntrospectionKit"),
    ],
    targets: [
        .target(
            name: "Login",
            dependencies: ["LoginUseCases", "FirebaseService", "Analytics", "CoreApp", "IntrospectionKit"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .target(
            name: "LoginUI",
            dependencies: [
                "Login",
                .product(name: "CoreUI", package: "CoreUI", condition: .when(platforms: [.iOS])),
            ],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(
            name: "LoginTests",
            dependencies: ["Login", "IntrospectionKit"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
    ]
)
