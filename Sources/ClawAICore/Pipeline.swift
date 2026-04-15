import Foundation

/// High-level facade used by the SwiftUI layer. Combines the prompt builder,
/// collector, and LLM runner so views only depend on one object.
public final class Pipeline: @unchecked Sendable {
    public let prompts: PromptBuilder
    public let llm: LLMRunner
    public let collector: SnapshotCollector

    public init(
        prompts: PromptBuilder = PromptBuilder.loadFromBundle(),
        llm: LLMRunner = MockLLMRunner(),
        collector: SnapshotCollector = SnapshotCollector()
    ) {
        self.prompts = prompts
        self.llm = llm
        self.collector = collector
    }

    // MARK: - Explain

    public func explain(rawOutput: String, question: String?) async throws -> AnalysisResult {
        let request = prompts.explain(rawOutput: rawOutput, userQuestion: question)
        let response = try await llm.complete(request)
        return ResponseParser.parse(response)
    }

    public func explainStream(
        rawOutput: String,
        question: String?
    ) -> AsyncThrowingStream<String, Error> {
        let request = prompts.explain(rawOutput: rawOutput, userQuestion: question)
        return llm.stream(request)
    }

    // MARK: - Diagnose

    public func diagnose(symptom: String) async throws -> (SystemSnapshot, AnalysisResult) {
        let snapshot = try collector.collect()
        let request = prompts.diagnose(symptom: symptom, snapshot: snapshot)
        let response = try await llm.complete(request)
        return (snapshot, ResponseParser.parse(response))
    }

    public func diagnoseStream(
        symptom: String
    ) throws -> (SystemSnapshot, AsyncThrowingStream<String, Error>) {
        let snapshot = try collector.collect()
        let request = prompts.diagnose(symptom: symptom, snapshot: snapshot)
        return (snapshot, llm.stream(request))
    }

    // MARK: - Suggest

    public func suggest(context: String) async throws -> AnalysisResult {
        let request = prompts.suggest(context: context)
        let response = try await llm.complete(request)
        return ResponseParser.parse(response)
    }
}
