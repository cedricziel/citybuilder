// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CityUI",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v18),
        .macOS(.v15),
        .tvOS(.v18)
    ],
    products: [
        .library(name: "CityUI", targets: ["CityUI"]),
        .library(name: "CityShell", targets: ["CityShell"])
    ],
    dependencies: [
        .package(path: "../CityCore"),
        .package(path: "../CityPersistence"),
        .package(path: "../CityRender2D")
    ],
    targets: [
        .target(
            name: "CityUI",
            dependencies: ["CityCore", "CityRender2D"],
            path: "Sources/CityUI",
            resources: [.copy("Resources/Localizable.xcstrings"), .copy("Resources/GameData.xcstrings")]
        ),
        // What the app shells share: CityUI's screens on CityPersistence's saves.
        .target(
            name: "CityShell",
            dependencies: ["CityUI", "CityCore", "CityPersistence"],
            path: "Sources/CityShell",
            resources: [.copy("Resources/TestTown.json.lzma")]
        ),
        .testTarget(
            name: "CityShellTests",
            dependencies: ["CityShell", "CityUI", "CityCore", "CityPersistence"],
            path: "Tests/CityShellTests"
        ),
        .testTarget(
            name: "CityUITests",
            dependencies: ["CityUI", "CityCore"],
            path: "Tests/CityUITests"
        )
    ]
)
