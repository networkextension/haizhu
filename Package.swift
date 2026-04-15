// swift-tools-version: 5.9
import PackageDescription

// ClawAI — OS-aware local AI assistant.
//
// Targets:
//   ClawAICore  — zero-dep library (Collector, Normalizer, LLMRunner protocol,
//                 MockLLMRunner, prompts). `swift test` builds only this.
//   ClawAIMLX   — MLX-backed LLMRunner using yarshure/mlx-swift-examples,
//                 which patches LLMModelFactory to load models from disk
//                 first instead of downloading from Hugging Face.
//   ClawAI      — SwiftUI app that wires it all together.
let package = Package(
    name: "ClawAI",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "ClawAI", targets: ["ClawAI"]),
        .library(name: "ClawAICore", targets: ["ClawAICore"]),
        .library(name: "ClawAIMLX", targets: ["ClawAIMLX"]),
    ],
    dependencies: [
        // yarshure's fork — patched LLMModelFactory + Tokenizer for local-disk
        // model loading. Pinned to a known-good revision for reproducibility.
        .package(
            url: "https://github.com/yarshure/mlx-swift-examples",
            revision: "e964629cc08457033da58603a51e19380e5df4fd"
        ),
        // The fork's Tokenizer.swift was written against swift-transformers 0.1.17.
        // 0.1.24 introduces an ambiguous `dictionary` member and breaks the build,
        // so pin the transitive dependency here to the known-good version.
        .package(
            url: "https://github.com/huggingface/swift-transformers",
            exact: "0.1.17"
        ),
    ],
    targets: [
        .executableTarget(
            name: "ClawAI",
            dependencies: ["ClawAICore", "ClawAIMLX"],
            path: "Sources/ClawAI"
        ),
        .target(
            name: "ClawAICore",
            path: "Sources/ClawAICore",
            resources: [.process("Resources")]
        ),
        .target(
            name: "ClawAIMLX",
            dependencies: [
                "ClawAICore",
                .product(name: "MLXLLM", package: "mlx-swift-examples"),
                .product(name: "MLXLMCommon", package: "mlx-swift-examples"),
            ],
            path: "Sources/ClawAIMLX"
        ),
        .testTarget(
            name: "ClawAICoreTests",
            dependencies: ["ClawAICore"],
            path: "Tests/ClawAICoreTests"
        ),
    ]
)
