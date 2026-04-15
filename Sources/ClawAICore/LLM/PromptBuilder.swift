import Foundation

/// Assembles the system + user prompts from the on-disk templates and
/// a payload (raw shell output or a normalized snapshot).
///
/// Templates are loaded from the ClawAICore bundle `Resources/Prompts/`.
public struct PromptBuilder {
    public let systemPrompt: String
    public let templates: [Capability: String]

    public init(systemPrompt: String, templates: [Capability: String]) {
        self.systemPrompt = systemPrompt
        self.templates = templates
    }

    public enum Capability: String {
        case explain, diagnose, suggest
    }

    public static func loadFromBundle() -> PromptBuilder {
        let bundle = Bundle.module
        let system = load(bundle: bundle, name: "system", ext: "md") ?? defaultSystemPrompt
        var map: [Capability: String] = [:]
        for cap in [Capability.explain, .diagnose, .suggest] {
            if let content = load(bundle: bundle, name: cap.rawValue, ext: "md") {
                map[cap] = content
            } else {
                map[cap] = defaultTemplate(for: cap)
            }
        }
        return PromptBuilder(systemPrompt: system, templates: map)
    }

    private static func load(bundle: Bundle, name: String, ext: String) -> String? {
        guard let url = bundle.url(forResource: name, withExtension: ext, subdirectory: "Prompts") else {
            return nil
        }
        return try? String(contentsOf: url, encoding: .utf8)
    }

    // MARK: - Public entry points

    public func explain(rawOutput: String, userQuestion: String?) -> LLMRequest {
        let template = templates[.explain] ?? PromptBuilder.defaultTemplate(for: .explain)
        let user = template
            .replacingOccurrences(of: "{{RAW_OUTPUT}}", with: rawOutput)
            .replacingOccurrences(of: "{{QUESTION}}", with: userQuestion ?? "Explain what this means.")
        return LLMRequest(systemPrompt: systemPrompt, userPrompt: user, temperature: 0.2)
    }

    public func diagnose(symptom: String, snapshot: SystemSnapshot) -> LLMRequest {
        let template = templates[.diagnose] ?? PromptBuilder.defaultTemplate(for: .diagnose)
        let jsonStr = (try? encodeSnapshot(snapshot)) ?? "{}"
        let user = template
            .replacingOccurrences(of: "{{SYMPTOM}}", with: symptom)
            .replacingOccurrences(of: "{{SNAPSHOT_JSON}}", with: jsonStr)
        return LLMRequest(systemPrompt: systemPrompt, userPrompt: user, temperature: 0.25, maxTokens: 1536)
    }

    public func suggest(context: String) -> LLMRequest {
        let template = templates[.suggest] ?? PromptBuilder.defaultTemplate(for: .suggest)
        let user = template.replacingOccurrences(of: "{{CONTEXT}}", with: context)
        return LLMRequest(systemPrompt: systemPrompt, userPrompt: user, temperature: 0.2)
    }

    // MARK: - Snapshot encoding

    public func encodeSnapshot(_ snapshot: SystemSnapshot) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(snapshot)
        return String(data: data, encoding: .utf8) ?? "{}"
    }

    // MARK: - Fallback templates (used if Resources aren't loaded)

    static let defaultSystemPrompt = """
You are a senior Unix systems engineer with 20+ years of experience in BSD, Linux and macOS internals, networking (TCP/IP, WireGuard, pf/iptables), and security. You read structured system snapshots or raw shell output and explain them in plain English with concrete next steps. You never invent processes, ports, or files that aren't in the input. When recommending commands, you output them inside SUGGEST blocks with clearly labeled risk and rollback fields.
"""

    static func defaultTemplate(for cap: Capability) -> String {
        switch cap {
        case .explain:
            return """
I am going to paste raw output from a macOS system command. Please explain what it means in plain English, flag anything that looks unusual, and suggest concrete next steps. Be concise and specific.

QUESTION: {{QUESTION}}

RAW OUTPUT:
```
{{RAW_OUTPUT}}
```

Respond with a SUMMARY, a FINDINGS list, NEXT STEPS, and zero or more SUGGEST blocks.
"""
        case .diagnose:
            return """
I am experiencing the following symptom: {{SYMPTOM}}

Here is the current system snapshot as JSON:
```json
{{SNAPSHOT_JSON}}
```

Based on the snapshot, diagnose the most likely causes ranked by probability, and produce one or more SUGGEST blocks with commands to investigate or fix the issue. Include risk and rollback for each.
"""
        case .suggest:
            return """
Given the following context, propose the minimal set of commands to fix the problem. Each command goes in a SUGGEST block with title, rationale, risk, and rollback.

CONTEXT:
{{CONTEXT}}
"""
        }
    }
}
