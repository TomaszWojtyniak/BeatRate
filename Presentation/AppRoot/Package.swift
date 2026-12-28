// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "AppRoot",
    defaultLocalization: "en",
    platforms: [.iOS(.v27), .macOS(.v27)],
    products: [
        // The root of the object tree and the app's navigation, without UI: the iOS app and the CLI both build it.
        .library(name: "AppRoot", targets: ["AppRoot"]),
        // The SwiftUI root the app shows; every file sits in `#if !LOGIC_ONLY`, so `./test` leaves them out.
        .library(name: "AppRootUI", targets: ["AppRootUI"]),
    ],
    dependencies: [
        .package(path: "../../Domain/AppUseCases"),
        .package(path: "../../Domain/Composition"),
        .package(path: "../../Domain/HomeUseCases"),
        .package(path: "../../Domain/ArtistUseCase"),
        .package(path: "../../Domain/SearchUse"),
        .package(path: "../../Domain/LoginUseCases"),
        .package(path: "../../Domain/SettingUseCases"),
        .package(path: "../../Domain/AccountUseCases"),
        .package(path: "../../Domain/SplashUseCases"),
        .package(path: "../../Data/Services/FirebaseService"),
        .package(path: "../../Data/Services/MusicKitService"),
        .package(path: "../../Data/Services/SpotifyService"),
        .package(path: "../../Data/Services/SwiftDataManager"),
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Core/CoreApp"),
        .package(path: "../../Core/IntrospectionKit"),
        .package(path: "../../Core/Models"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../Account"),
        .package(path: "../AlbumDetails"),
        .package(path: "../ArtistDetails"),
        .package(path: "../Home"),
        .package(path: "../Login"),
        .package(path: "../Onboarding"),
        .package(path: "../Search"),
        .package(path: "../Settings"),
        .package(path: "../Splash"),
    ],
    targets: [
        .target(
            name: "AppRoot",
            dependencies: [
                .product(name: "Composition", package: "Composition"),
                .product(name: "Splash", package: "Splash"),
                .product(name: "Home", package: "Home"),
                .product(name: "AlbumDetails", package: "AlbumDetails"),
                .product(name: "ArtistDetails", package: "ArtistDetails"),
                .product(name: "Search", package: "Search"),
                .product(name: "Settings", package: "Settings"),
                .product(name: "Login", package: "Login"),
                .product(name: "Onboarding", package: "Onboarding"),
                .product(name: "Account", package: "Account"),
                "AccountUseCases",
                "LoginUseCases",
                "SettingUseCases",
                "SplashUseCases",
                "ArtistUseCase",
                "SearchUse",
                "HomeUseCases",
                "AppUseCases",
                "Analytics",
                "CoreApp",
                "IntrospectionKit",
                "Models",
            ],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .target(
            name: "AppRootUI",
            dependencies: [
                "AppRoot",
                .product(name: "SplashUI", package: "Splash"),
                .product(name: "CoreUI", package: "CoreUI"),
                .product(name: "LoginUI", package: "Login"),
                .product(name: "OnboardingUI", package: "Onboarding"),
                .product(name: "AccountUI", package: "Account"),
                .product(name: "AlbumDetailsUI", package: "AlbumDetails"),
                .product(name: "ArtistDetailsUI", package: "ArtistDetails"),
                .product(name: "HomeUI", package: "Home"),
                .product(name: "SearchUI", package: "Search"),
            ],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(
            name: "AppRootTests",
            dependencies: [
                "AppRoot",
                "HomeUseCases",
                "ArtistUseCase",
                "SearchUse",
                "LoginUseCases",
                "SettingUseCases",
                "AccountUseCases",
                "SplashUseCases",
                .product(name: "Onboarding", package: "Onboarding"),
                "FirebaseService",
                "MusicKitService",
                "SpotifyService",
                "SwiftDataManager",
            ],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
    ]
)
