// swift-tools-version: 5.9
import PackageDescription

// ClawAI — OS-aware local AI assistant.
//
// v0.1 intentionally ships with ZERO external dependencies so `swift build`
// runs offline in seconds. The LLM layer uses a protocol + MockLLMRunner
// for the demo. To wire in real MLX inference later, add:
//
//   .package(url: "https://github.com/ml-explore/mlx-swift", from: "0.18.0"),
//   .package(url: "https://github.com/ml-explore/mlx-swift-examples", branch: "main"),
//
// and a new MLXLLMRunner target that conforms to LLMRunner.
let package = Package(
    name: "ClawAI",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "ClawAI", targets: ["ClawAI"]),
        .library(name: "ClawAICore", targets: ["ClawAICore"]),
    ],
    targets: [
        .executableTarget(
            name: "ClawAI",
            dependencies: ["ClawAICore"],
            path: "Sources/ClawAI"
        ),
        .target(
            name: "ClawAICore",
            path: "Sources/ClawAICore",
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "ClawAICoreTests",
            dependencies: ["ClawAICore"],
            path: "Tests/ClawAICoreTests"
        ),
    ]
)
