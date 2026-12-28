// swift-tools-version: 6.4
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "AccountUseCases",
    platforms: [.iOS(.v27), .macOS(.v27)],
    products: [
        // Products define the executables and libraries a package produces, making them visible to other packages.
        .library(
            name: "AccountUseCases",
            targets: ["AccountUseCases"]
        ),
    ],
    dependencies: [
        .package(path: "../../Core/CoreApp"),
        .package(path: "../../Core/Models"),
        .package(path: "../../Data/Repositories/AccountRepository"),
        .package(path: "../../Data/Repositories/HomeRepository"),
        .package(path: "../../Data/Services/SwiftDataManager"),
    ],
    targets: [
        // Targets are the basic building blocks of a package, defining a module or a test suite.
        // Targets can depend on other targets in this package and products from dependencies.
        .target(
            name: "AccountUseCases",
            dependencies: [
                "CoreApp",
                "Models",
                "AccountRepository",
                "HomeRepository",
                "SwiftDataManager"
            ],
            swiftSettings: [
                .defaultIsolation(MainActor.self)
            ]
        ),
        .testTarget(
            name: "AccountUseCasesTests",
            dependencies: ["AccountUseCases"]
        ),
    ]
)
