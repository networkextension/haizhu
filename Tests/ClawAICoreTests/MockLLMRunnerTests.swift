import XCTest
@testable import ClawAICore

final class MockLLMRunnerTests: XCTestCase {
    func testExplainLSOF443ReturnsSuggestion() async throws {
        let runner = MockLLMRunner(streamChunkDelayMS: 0)
        let req = LLMRequest(
            systemPrompt: "sys",
            userPrompt: "Here is the output of lsof -i :443. Explain it."
        )
        let response = try await runner.complete(req)
        let result = ResponseParser.parse(response)
        XCTAssertFalse(result.summary.isEmpty)
        XCTAssertFalse(result.suggestions.isEmpty)
        XCTAssertEqual(result.suggestions.first?.risk, .low)
    }

    func testDiagnoseWireGuardProducesTwoSuggestions() async throws {
        let runner = MockLLMRunner(streamChunkDelayMS: 0)
        let req = LLMRequest(
            systemPrompt: "sys",
            userPrompt: "Symptom: wireguard is flapping every 10 minutes."
        )
        let response = try await runner.complete(req)
        let result = ResponseParser.parse(response)
        XCTAssertGreaterThanOrEqual(result.suggestions.count, 2)
    }

    func testStreamYieldsAccumulatedText() async throws {
        let runner = MockLLMRunner(streamChunkDelayMS: 0)
        let req = LLMRequest(systemPrompt: "sys", userPrompt: "lsof -i :443")
        var accumulated = ""
        for try await chunk in runner.stream(req) {
            accumulated += chunk
        }
        XCTAssertTrue(accumulated.contains("SUMMARY"))
    }
}
