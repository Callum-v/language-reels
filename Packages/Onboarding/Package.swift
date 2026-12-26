// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Onboarding",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "OnboardingCore", targets: ["OnboardingCore"]),
        .library(name: "OnboardingUI", targets: ["OnboardingUI"]),
    ],
    targets: [
        // Pure Foundation: flow state machine, pinyin/tone rules, primer content, starter deck, quiz.
        // Builds and tests on Linux too.
        .target(name: "OnboardingCore"),
        // SwiftUI screens, haptics, zh-CN speech. iOS 17+.
        .target(name: "OnboardingUI", dependencies: ["OnboardingCore"]),
        .testTarget(name: "OnboardingCoreTests", dependencies: ["OnboardingCore"]),
    ]
)
