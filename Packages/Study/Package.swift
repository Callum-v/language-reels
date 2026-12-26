// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Study",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "StudyCore", targets: ["StudyCore"]),
        .library(name: "StudyUI", targets: ["StudyUI"]),
    ],
    targets: [
        // Pure Foundation: word list + grammar models, tiers, daily batches,
        // progress tracking and storage. Builds and tests on Linux.
        .target(name: "StudyCore", resources: [.process("Resources")]),
        // SwiftUI views (dark-friendly), AVSpeechSynthesizer audio.
        .target(name: "StudyUI", dependencies: ["StudyCore"]),
        .testTarget(name: "StudyCoreTests", dependencies: ["StudyCore"]),
    ]
)
