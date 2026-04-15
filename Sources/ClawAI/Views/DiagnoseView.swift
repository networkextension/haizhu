import SwiftUI
import ClawAICore

struct DiagnoseView: View {
    @EnvironmentObject var state: AppState

    private let symptoms = [
        "wireguard flapping",
        "ssh dropping mid-session",
        "network slow",
        "high_cpu on unknown process",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header

            HSplitView {
                snapshotPane
                    .frame(minWidth: 320)
                diagnosisPane
                    .frame(minWidth: 380)
            }
        }
        .padding(16)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Diagnose a symptom")
                    .font(.title2.bold())
                Text("ClawAI collects a local snapshot (ps, lsof, netstat, uptime) and reasons about the cause.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Menu("Symptom: \(state.selectedSymptom)") {
                ForEach(symptoms, id: \.self) { s in
                    Button(s) { state.selectedSymptom = s }
                }
            }
            Button(action: { state.runDiagnose() }) {
                Label(state.diagnoseIsRunning ? "Collecting…" : "Diagnose", systemImage: "stethoscope")
            }
            .keyboardShortcut(.return, modifiers: [.command])
            .disabled(state.diagnoseIsRunning)
        }
    }

    private var snapshotPane: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("System snapshot")
                    .font(.headline)
                if let snap = state.diagnoseSnapshot {
                    snapshotDetail(snap)
                } else if let error = state.diagnoseError {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red)
                } else {
                    Text("Run Diagnose to capture a snapshot.")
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

    private func snapshotDetail(_ snap: SystemSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            row("Host", snap.host.os)
            row("Uptime", "\(snap.host.uptimeSec) sec")
            row("Load", snap.host.loadAvg.map { String(format: "%.2f", $0) }.joined(separator: ", "))
            row("Processes", "\(snap.processes.count)")
            row("Listeners", "\(snap.network.listeners.count)")
            row("Connections", "\(snap.network.connections.count)")
            row("Anomalies", "\(snap.anomalies.count)")

            if !snap.anomalies.isEmpty {
                Divider()
                Text("Anomalies").font(.caption.bold()).foregroundStyle(.secondary)
                ForEach(snap.anomalies, id: \.ref) { a in
                    HStack(spacing: 6) {
                        Circle().fill(colorForScore(a.score)).frame(width: 8, height: 8)
                        Text(a.note).font(.caption)
                    }
                }
            }
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(.caption).foregroundStyle(.secondary).frame(width: 90, alignment: .leading)
            Text(value).font(.caption).textSelection(.enabled)
            Spacer()
        }
    }

    private func colorForScore(_ score: Double) -> Color {
        if score >= 0.7 { return .red }
        if score >= 0.4 { return .orange }
        return .yellow
    }

    private var diagnosisPane: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Diagnosis")
                    .font(.headline)
                if let result = state.diagnoseResult {
                    AnalysisView(result: result)
                } else if !state.diagnoseStreaming.isEmpty {
                    Text(state.diagnoseStreaming).textSelection(.enabled)
                } else {
                    Text("Waiting for diagnosis.")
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
    DiagnoseView().environmentObject(AppState())
}
