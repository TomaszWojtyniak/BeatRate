// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "Onboarding",
    defaultLocalization: "en",
    platforms: [.iOS(.v27), .macOS(.v27)],
    products: [
        // The onboarding and the player picker as view models: builds and tests on macOS, drives the CLI.
        .library(name: "Onboarding", targets: ["Onboarding"]),
        // The SwiftUI views (onboarding, picker, Apple Music explainer); every file sits in `#if !LOGIC_ONLY`, so `./test` leaves them out.
        .library(name: "OnboardingUI", targets: ["OnboardingUI"]),
    ],
    dependencies: [
        .package(path: "../../Core/Models"),
        .package(path: "../../Core/CoreApp"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Core/IntrospectionKit"),
        .package(path: "../../Data/Services/FirebaseService"),
        .package(path: "../../Domain/AccountUseCases"),
        .package(path: "../../Domain/LoginUseCases"),
        .package(path: "../../Domain/SearchUse"),
        .package(path: "../../Domain/SettingUseCases"),
        // The rating scale and card, and the sign-in, are the app's own.
        .package(path: "../AlbumDetails"),
        .package(path: "../Login"),
    ],
    targets: [
        .target(
            name: "Onboarding",
            dependencies: ["Models", "CoreApp", "Analytics", "IntrospectionKit", "AccountUseCases", "SearchUse",
                           "SettingUseCases", "AlbumDetails", "Login"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .target(
            name: "OnboardingUI",
            dependencies: [
                "Onboarding",
                .product(name: "AlbumDetailsUI", package: "AlbumDetails"),
                .product(name: "CoreUI", package: "CoreUI"),
                .product(name: "LoginUI", package: "Login"),
            ],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(
            name: "OnboardingTests",
            dependencies: ["Onboarding", "IntrospectionKit", "LoginUseCases", "FirebaseService"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
    ],
    swiftLanguageModes: [.v6]
)
