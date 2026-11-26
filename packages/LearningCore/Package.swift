// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LearningCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "LearningCore", targets: ["LearningCore"]),
        .executable(name: "validate-content", targets: ["ValidateContentCLI"]),
    ],
    targets: [
        // Pure learning logic. Foundation only (see AGENT-RULES.md and scripts/check-core-purity.sh).
        .target(name: "LearningCore"),
        .executableTarget(name: "ValidateContentCLI", dependencies: ["LearningCore"]),
        .testTarget(name: "LearningCoreTests", dependencies: ["LearningCore"]),
    ]
)
