import SwiftUI
import ClawAICore

struct SuggestView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Suggested commands")
                    .font(.title2.bold())
                Text("Copy-only command cards. ClawAI never runs these for you.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            if let diag = state.diagnoseResult, !diag.suggestions.isEmpty {
                sectionHeader("From last Diagnose")
                ForEach(diag.suggestions) { SuggestionCardView(suggestion: $0) }
            }

            if let explain = state.explainResult, !explain.suggestions.isEmpty {
                sectionHeader("From last Explain")
                ForEach(explain.suggestions) { SuggestionCardView(suggestion: $0) }
            }

            if (state.diagnoseResult?.suggestions.isEmpty ?? true)
                && (state.explainResult?.suggestions.isEmpty ?? true) {
                Text("No suggestions yet. Run Explain or Diagnose first.")
                    .foregroundStyle(.secondary)
                    .italic()
            }
            Spacer()
        }
        .padding(16)
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title).font(.caption.bold()).foregroundStyle(.secondary)
    }
}

#Preview {
    SuggestView().environmentObject(AppState())
}
