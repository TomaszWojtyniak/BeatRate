// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "Settings",
    defaultLocalization: "en",
    platforms: [.iOS(.v27), .macOS(.v27)],
    products: [
        // Settings and account deletion as view models: build and test on macOS, drive the CLI.
        .library(name: "Settings", targets: ["Settings"]),
        // The SwiftUI views; every file sits in `#if os(iOS)`.
        .library(name: "SettingsUI", targets: ["SettingsUI"]),
    ],
    dependencies: [
        .package(path: "../../Domain/SplashUseCases"),
        .package(path: "../../Domain/SettingUseCases"),
        .package(path: "../../Data/Services/FirebaseService"),
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/Models"),
        .package(path: "../../Core/CoreApp"),
        .package(path: "../../Core/IntrospectionKit"),
        .package(path: "../Onboarding"),
    ],
    targets: [
        .target(
            name: "Settings",
            dependencies: ["SplashUseCases", "SettingUseCases", "FirebaseService", "Analytics", "Models", "CoreApp",
                           "IntrospectionKit"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .target(
            name: "SettingsUI",
            dependencies: [
                "Settings",
                .product(name: "CoreUI", package: "CoreUI", condition: .when(platforms: [.iOS])),
                .product(name: "Onboarding", package: "Onboarding", condition: .when(platforms: [.iOS])),
                .product(name: "OnboardingUI", package: "Onboarding", condition: .when(platforms: [.iOS])),
            ],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(
            name: "SettingsTests",
            dependencies: ["Settings", "IntrospectionKit"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
    ]
)
