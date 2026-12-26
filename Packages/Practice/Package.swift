// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Practice",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "PracticeCore", targets: ["PracticeCore"]),
        .library(name: "PracticeUI", targets: ["PracticeUI"]),
    ],
    targets: [
        // Pure Foundation logic: pinyin parsing, tone trainer, listening quiz,
        // pinyin typing drill, clip quiz, session scoring. Builds and tests on Linux.
        .target(name: "PracticeCore"),
        // SwiftUI views (dark-first), haptics, AVSpeechSynthesizer audio.
        .target(name: "PracticeUI", dependencies: ["PracticeCore"]),
        .testTarget(name: "PracticeCoreTests", dependencies: ["PracticeCore"]),
    ]
)
