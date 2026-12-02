// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "Onboarding",
    defaultLocalization: "en",
    platforms: [.iOS(.v27), .macOS(.v27)],
    products: [
        // The player picker as a view model: builds and tests on macOS, drives the CLI.
        .library(name: "Onboarding", targets: ["Onboarding"]),
        // The SwiftUI views (picker, Apple Music explainer); every file sits in `#if os(iOS)`.
        .library(name: "OnboardingUI", targets: ["OnboardingUI"]),
    ],
    dependencies: [
        .package(path: "../../Core/Models"),
        .package(path: "../../Core/CoreApp"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Core/IntrospectionKit"),
        .package(path: "../../Domain/SettingUseCases"),
    ],
    targets: [
        .target(
            name: "Onboarding",
            dependencies: ["Models", "CoreApp", "Analytics", "IntrospectionKit", "SettingUseCases"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .target(
            name: "OnboardingUI",
            dependencies: [
                "Onboarding",
                .product(name: "CoreUI", package: "CoreUI", condition: .when(platforms: [.iOS])),
            ],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(
            name: "OnboardingTests",
            dependencies: ["Onboarding", "IntrospectionKit"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
    ],
    swiftLanguageModes: [.v6]
)
