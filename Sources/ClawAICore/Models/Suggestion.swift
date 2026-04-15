import Foundation

/// A suggested command to fix / investigate an issue.
/// Displayed as a card in the UI. ClawAI never executes these —
/// the user copies and runs them manually.
public struct Suggestion: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var command: String
    public var rationale: String
    public var risk: RiskLevel
    public var rollback: String?

    public init(
        id: String = UUID().uuidString,
        title: String,
        command: String,
        rationale: String,
        risk: RiskLevel,
        rollback: String? = nil
    ) {
        self.id = id
        self.title = title
        self.command = command
        self.rationale = rationale
        self.risk = risk
        self.rollback = rollback
    }
}

public enum RiskLevel: String, Codable, Sendable, CaseIterable {
    case low, medium, high

    public var score: Double {
        switch self {
        case .low: return 0.2
        case .medium: return 0.55
        case .high: return 0.9
        }
    }

    public var label: String {
        switch self {
        case .low: return "Low risk"
        case .medium: return "Medium risk"
        case .high: return "High risk — review carefully"
        }
    }
}

/// The outcome of an Explain / Diagnose call. Kept separate from
/// the raw LLM string so the UI can render structured pieces.
public struct AnalysisResult: Equatable, Sendable {
    public var summary: String
    public var findings: [String]
    public var suggestions: [Suggestion]
    public var rawModelOutput: String

    public init(
        summary: String,
        findings: [String] = [],
        suggestions: [Suggestion] = [],
        rawModelOutput: String = ""
    ) {
        self.summary = summary
        self.findings = findings
        self.suggestions = suggestions
        self.rawModelOutput = rawModelOutput
    }
}
