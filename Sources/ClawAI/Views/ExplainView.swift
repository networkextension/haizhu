import SwiftUI
import ClawAICore

struct ExplainView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header

            HSplitView {
                inputPane
                    .frame(minWidth: 320)
                outputPane
                    .frame(minWidth: 380)
            }
        }
        .padding(16)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Explain system output")
                    .font(.title2.bold())
                Text("Paste the output of `lsof`, `ps`, `netstat`, etc. ClawAI will explain it like a senior Unix engineer.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button(action: { state.runExplain() }) {
                Label(state.explainIsRunning ? "Thinking…" : "Explain", systemImage: "sparkles")
            }
            .keyboardShortcut(.return, modifiers: [.command])
            .disabled(state.explainIsRunning || state.explainInput.isEmpty)
        }
    }

    private var inputPane: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Question")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            TextField("What do you want to know?", text: $state.explainQuestion)
                .textFieldStyle(.roundedBorder)

            Text("Raw output")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            TextEditor(text: $state.explainInput)
                .font(.system(.body, design: .monospaced))
                .frame(minHeight: 200)
                .border(Color.secondary.opacity(0.3))
        }
    }

    private var outputPane: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let error = state.explainError {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red)
                }

                if let result = state.explainResult {
                    AnalysisView(result: result)
                } else if !state.explainStreaming.isEmpty {
                    Text(state.explainStreaming)
                        .font(.system(.body, design: .default))
                        .textSelection(.enabled)
                } else {
                    Text("Click Explain to run. No network. Everything stays on this machine.")
                        .foregroundStyle(.secondary)
                        .italic()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
        }
        .background(Color(NSColor.textBackgroundColor))
        .cornerRadius(6)
    }
}

#Preview {
    ExplainView().environmentObject(AppState())
}
