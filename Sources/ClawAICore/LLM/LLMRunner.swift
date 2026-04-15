import Foundation

public struct LLMRequest: Sendable {
    public var systemPrompt: String
    public var userPrompt: String
    public var temperature: Double
    public var maxTokens: Int

    public init(systemPrompt: String, userPrompt: String, temperature: Double = 0.2, maxTokens: Int = 1024) {
        self.systemPrompt = systemPrompt
        self.userPrompt = userPrompt
        self.temperature = temperature
        self.maxTokens = maxTokens
    }
}

/// Backend-agnostic LLM interface. Swap `MockLLMRunner` for `MLXLLMRunner`
/// (or an HTTP runner) without touching call sites.
public protocol LLMRunner: Sendable {
    /// Non-streaming call. Returns the full completion when done.
    func complete(_ request: LLMRequest) async throws -> String

    /// Streaming call. Each yield is a token / chunk. Default impl
    /// falls back to `complete` and yields a single chunk so conformers
    /// don't have to implement both.
    func stream(_ request: LLMRequest) -> AsyncThrowingStream<String, Error>
}

public extension LLMRunner {
    func stream(_ request: LLMRequest) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            Task {
                do {
                    let full = try await self.complete(request)
                    continuation.yield(full)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }
}

public enum LLMError: Error {
    case backendUnavailable(String)
    case contextOverflow
    case decodeFailed(String)
}
