// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Discover",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "DiscoverCore", targets: ["DiscoverCore"]),
        .library(name: "DiscoverUI", targets: ["DiscoverUI"]),
    ],
    targets: [
        // Pure Foundation: stroke data + SVG path parsing, sentence bank, word of the day,
        // comprehensible-input playlist scoring. Builds and tests on Linux too.
        .target(
            name: "DiscoverCore",
            resources: [.copy("Resources/strokes.json"), .copy("Resources/hsk_words.json")]
        ),
        // SwiftUI views (dark-first): stroke-order animation, WOTD hero, sentence bank, playlist.
        .target(name: "DiscoverUI", dependencies: ["DiscoverCore"]),
        .testTarget(name: "DiscoverCoreTests", dependencies: ["DiscoverCore"]),
    ]
)
