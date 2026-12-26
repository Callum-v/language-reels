// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Incentives",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "IncentivesCore", targets: ["IncentivesCore"]),
        .library(name: "IncentivesUI", targets: ["IncentivesUI"]),
    ],
    targets: [
        // Pure Foundation logic: streaks, XP, goals, achievements, HSK. Builds and tests on Linux too.
        .target(name: "IncentivesCore"),
        // SwiftUI views, @Observable store, local notification reminders.
        .target(name: "IncentivesUI", dependencies: ["IncentivesCore"]),
        .testTarget(name: "IncentivesCoreTests", dependencies: ["IncentivesCore"]),
    ]
)
