import Foundation
import MLX
import MLXLLM
import MLXLMCommon
import MLXRandom
import ClawAICore

/// MLX-backed implementation of `LLMRunner`. Loads a model from a local
/// directory (no Hugging Face download), reuses the loaded `ModelContainer`
/// across calls, and streams tokens through `MLXLMCommon.generate`.
///
/// Requires yarshure/mlx-swift-examples, whose `LLMModelFactory.load` is
/// patched to load from disk first. With this fork + `ModelConfiguration(directory:)`
/// the model is loaded entirely offline.
public final class MLXLLMRunner: LLMRunner, @unchecked Sendable {

    public struct Config: Sendable {
        public var modelDirectory: URL
        public var maxTokens: Int
        public var temperature: Float
        public var gpuCacheLimitMB: Int

        public init(
            modelDirectory: URL,
            maxTokens: Int = 1024,
            temperature: Float = 0.2,
            gpuCacheLimitMB: Int = 1024
        ) {
            self.modelDirectory = modelDirectory
            self.maxTokens = maxTokens
            self.temperature = temperature
            self.gpuCacheLimitMB = gpuCacheLimitMB
        }
    }

    public enum LoadStatus: Sendable {
        case idle
        case loading
        case ready
        case failed(String)
    }

    private let config: Config
    private let loader: ContainerLoader

    public init(config: Config) {
        self.config = config
        MLX.GPU.set(cacheLimit: config.gpuCacheLimitMB * 1024 * 1024)
        self.loader = ContainerLoader(directory: config.modelDirectory)
    }

    /// True if the directory exists and looks like an MLX model
    /// (contains a config.json and at least one weights shard).
    public static func looksLikeModelDirectory(_ url: URL) -> Bool {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue else {
            return false
        }
        let configURL = url.appendingPathComponent("config.json")
        guard fm.fileExists(atPath: configURL.path) else { return false }
        if let entries = try? fm.contentsOfDirectory(atPath: url.path) {
            return entries.contains(where: { $0.hasSuffix(".safetensors") || $0.hasSuffix(".npz") })
        }
        return false
    }

    public var status: LoadStatus {
        get async { await loader.status }
    }

    /// Force-load the model. Useful to warm the cache at app launch.
    public func preload() async throws {
        _ = try await loader.load()
    }

    // MARK: - LLMRunner

    public func complete(_ request: LLMRequest) async throws -> String {
        let container = try await loader.load()
        let userInput = makeUserInput(request)
        let params = makeParameters(request)

        return try await container.perform { (context: ModelContext) -> String in
            let lmInput = try await context.processor.prepare(input: userInput)
            MLXRandom.seed(UInt64(Date().timeIntervalSince1970 * 1000))
            let stream = try MLXLMCommon.generate(
                input: lmInput,
                parameters: params,
                context: context
            )
            var output = ""
            for await event in stream {
                try Task.checkCancellation()
                if case .chunk(let s) = event {
                    output += s
                }
            }
            return output
        }
    }

    public func stream(_ request: LLMRequest) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let container = try await self.loader.load()
                    let userInput = self.makeUserInput(request)
                    let params = self.makeParameters(request)

                    try await container.perform { (context: ModelContext) -> Void in
                        let lmInput = try await context.processor.prepare(input: userInput)
                        MLXRandom.seed(UInt64(Date().timeIntervalSince1970 * 1000))
                        let s = try MLXLMCommon.generate(
                            input: lmInput,
                            parameters: params,
                            context: context
                        )
                        for await event in s {
                            try Task.checkCancellation()
                            if case .chunk(let str) = event {
                                continuation.yield(str)
                            }
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    // MARK: - Helpers

    private func makeUserInput(_ request: LLMRequest) -> UserInput {
        UserInput(chat: [
            .system(request.systemPrompt),
            .user(request.userPrompt),
        ])
    }

    private func makeParameters(_ request: LLMRequest) -> GenerateParameters {
        GenerateParameters(
            maxTokens: request.maxTokens,
            temperature: Float(request.temperature)
        )
    }
}

/// Serializes ModelContainer loading. Multiple concurrent callers will
/// share a single in-flight load and observe the same loaded container.
private actor ContainerLoader {
    private let directory: URL
    private var container: ModelContainer?
    private var inFlight: Task<ModelContainer, Error>?
    private(set) var status: MLXLLMRunner.LoadStatus = .idle

    init(directory: URL) {
        self.directory = directory
    }

    func load() async throws -> ModelContainer {
        if let container { return container }
        if let inFlight { return try await inFlight.value }

        let dir = self.directory
        status = .loading
        let task = Task<ModelContainer, Error> {
            let modelConfig = ModelConfiguration(directory: dir)
            return try await LLMModelFactory.shared.loadContainer(
                configuration: modelConfig
            ) { _ in
                // Local load; progress callback is unused but required.
            }
        }
        inFlight = task

        do {
            let loaded = try await task.value
            container = loaded
            inFlight = nil
            status = .ready
            return loaded
        } catch {
            inFlight = nil
            status = .failed(error.localizedDescription)
            throw error
        }
    }
}
