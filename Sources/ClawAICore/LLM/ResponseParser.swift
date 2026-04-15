import Foundation

/// Parses a model response that follows the PromptBuilder contract:
///   SUMMARY: ...
///   FINDINGS: ... (bulleted)
///   NEXT STEPS: ... (bulleted, optional)
///   SUGGEST:
///     title: ...
///     command: ...
///     rationale: ...
///     risk: low|medium|high
///     rollback: ...
///
/// The parser is deliberately forgiving — if the model deviates, we fall
/// back to `summary = full text, findings = [], suggestions = []`.
public enum ResponseParser {
    public static func parse(_ text: String) -> AnalysisResult {
        var summary = ""
        var findings: [String] = []
        var suggestions: [Suggestion] = []

        // Summary
        if let range = text.range(of: "SUMMARY:") {
            let tail = text[range.upperBound...]
            let end = tail.range(of: "\n\n") ?? tail.range(of: "FINDINGS:")
            let summaryChunk = end.map { String(tail[..<$0.lowerBound]) } ?? String(tail)
            summary = summaryChunk.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        // Findings — lines starting with "- " in a FINDINGS block
        if let range = text.range(of: "FINDINGS:") {
            let tail = text[range.upperBound...]
            let end = tail.range(of: "NEXT STEPS:") ?? tail.range(of: "SUGGEST:")
            let block = end.map { String(tail[..<$0.lowerBound]) } ?? String(tail)
            for line in block.split(whereSeparator: \.isNewline) {
                let t = line.trimmingCharacters(in: .whitespaces)
                if t.hasPrefix("- ") {
                    findings.append(String(t.dropFirst(2)))
                }
            }
        }

        // Suggestions — one block per "SUGGEST:" occurrence
        var searchStart = text.startIndex
        while let suggestRange = text.range(of: "SUGGEST:", range: searchStart..<text.endIndex) {
            let afterHeader = suggestRange.upperBound
            let nextSuggest = text.range(of: "SUGGEST:", range: afterHeader..<text.endIndex)
            let blockEnd = nextSuggest?.lowerBound ?? text.endIndex
            let block = String(text[afterHeader..<blockEnd])
            if let s = parseSuggestBlock(block) {
                suggestions.append(s)
            }
            searchStart = blockEnd
        }

        if summary.isEmpty { summary = text.trimmingCharacters(in: .whitespacesAndNewlines) }

        return AnalysisResult(
            summary: summary,
            findings: findings,
            suggestions: suggestions,
            rawModelOutput: text
        )
    }

    private static func parseSuggestBlock(_ block: String) -> Suggestion? {
        var title: String?
        var command: String?
        var rationale: String?
        var risk: RiskLevel = .low
        var rollback: String?

        for rawLine in block.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if let value = extractField(line, key: "title") { title = value }
            else if let value = extractField(line, key: "command") { command = value }
            else if let value = extractField(line, key: "rationale") { rationale = value }
            else if let value = extractField(line, key: "risk") {
                risk = RiskLevel(rawValue: value.lowercased()) ?? .low
            }
            else if let value = extractField(line, key: "rollback") { rollback = value }
        }

        guard let t = title, let c = command, let r = rationale else { return nil }
        return Suggestion(title: t, command: c, rationale: r, risk: risk, rollback: rollback)
    }

    private static func extractField(_ line: String, key: String) -> String? {
        let prefix = "\(key):"
        guard line.lowercased().hasPrefix(prefix) else { return nil }
        return String(line.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces)
    }
}
