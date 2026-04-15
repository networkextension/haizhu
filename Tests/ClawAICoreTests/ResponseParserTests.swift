import XCTest
@testable import ClawAICore

final class ResponseParserTests: XCTestCase {
    func testParsesFullResponse() {
        let text = """
SUMMARY: Short summary line here. Two sentences.

FINDINGS:
- first finding
- second finding
NEXT STEPS:
- step one
SUGGEST:
title: Do the thing
command: ls -la /tmp
rationale: It lists the files.
risk: low
rollback: (read-only, nothing to roll back)
"""
        let result = ResponseParser.parse(text)
        XCTAssertTrue(result.summary.hasPrefix("Short summary"))
        XCTAssertEqual(result.findings, ["first finding", "second finding"])
        XCTAssertEqual(result.suggestions.count, 1)
        XCTAssertEqual(result.suggestions[0].command, "ls -la /tmp")
        XCTAssertEqual(result.suggestions[0].risk, .low)
    }

    func testParsesMultipleSuggestBlocks() {
        let text = """
SUMMARY: two suggestions

SUGGEST:
title: first
command: echo 1
rationale: prints one
risk: low
rollback: n/a
SUGGEST:
title: second
command: echo 2
rationale: prints two
risk: medium
rollback: n/a
"""
        let result = ResponseParser.parse(text)
        XCTAssertEqual(result.suggestions.count, 2)
        XCTAssertEqual(result.suggestions[0].title, "first")
        XCTAssertEqual(result.suggestions[1].title, "second")
        XCTAssertEqual(result.suggestions[1].risk, .medium)
    }

    func testFallsBackOnMalformed() {
        let text = "just a plain blob with no structure"
        let result = ResponseParser.parse(text)
        XCTAssertEqual(result.summary, "just a plain blob with no structure")
        XCTAssertTrue(result.findings.isEmpty)
        XCTAssertTrue(result.suggestions.isEmpty)
    }
}
