// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AnkiStreakCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "AnkiStreakCore", targets: ["AnkiStreakCore"]),
    ],
    targets: [
        .target(name: "AnkiStreakCore"),
        .testTarget(name: "AnkiStreakCoreTests", dependencies: ["AnkiStreakCore"]),
    ]
)
