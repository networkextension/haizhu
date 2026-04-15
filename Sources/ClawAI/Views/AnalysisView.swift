import SwiftUI
import ClawAICore

struct AnalysisView: View {
    let result: AnalysisResult

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !result.summary.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Summary").font(.caption.bold()).foregroundStyle(.secondary)
                    Text(result.summary).textSelection(.enabled)
                }
            }

            if !result.findings.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Findings").font(.caption.bold()).foregroundStyle(.secondary)
                    ForEach(Array(result.findings.enumerated()), id: \.offset) { _, f in
                        HStack(alignment: .top, spacing: 6) {
                            Text("•")
                            Text(f).textSelection(.enabled)
                        }
                    }
                }
            }

            if !result.suggestions.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Suggestions").font(.caption.bold()).foregroundStyle(.secondary)
                    ForEach(result.suggestions) { s in
                        SuggestionCardView(suggestion: s)
                    }
                }
            }
        }
    }
}
