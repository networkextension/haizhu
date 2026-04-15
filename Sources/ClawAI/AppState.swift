import Foundation
import SwiftUI
import ClawAICore
import ClawAIMLX

@MainActor
final class AppState: ObservableObject {

    enum Backend: Equatable {
        case mock
        case mlx(URL)

        var label: String {
            switch self {
            case .mock: return "Mock LLM (offline demo)"
            case .mlx(let url): return "MLX · \(url.lastPathComponent)"
            }
        }
    }

    @Published private(set) var backend: Backend = .mock
    enum Tab: String, CaseIterable, Identifiable {
        case explain = "Explain"
        case diagnose = "Diagnose"
        case suggest = "Suggest"
        var id: String { rawValue }

        var systemImage: String {
            switch self {
            case .explain:  return "text.magnifyingglass"
            case .diagnose: return "stethoscope"
            case .suggest:  return "wand.and.stars"
            }
        }
    }

    @Published var selectedTab: Tab = .explain

    // Explain state
    @Published var explainInput: String = AppState.sampleLSOF
    @Published var explainQuestion: String = "What is this and is it normal?"
    @Published var explainStreaming: String = ""
    @Published var explainResult: AnalysisResult?
    @Published var explainIsRunning = false
    @Published var explainError: String?

    // Diagnose state
    @Published var selectedSymptom: String = "wireguard flapping"
    @Published var diagnoseSnapshot: SystemSnapshot?
    @Published var diagnoseStreaming: String = ""
    @Published var diagnoseResult: AnalysisResult?
    @Published var diagnoseIsRunning = false
    @Published var diagnoseError: String?

    // Suggest state
    @Published var suggestContext: String = ""
    @Published var suggestResult: AnalysisResult?
    @Published var suggestIsRunning = false

    let pipeline: Pipeline

    init(pipeline: Pipeline? = nil) {
        if let pipeline {
            self.pipeline = pipeline
            return
        }
        if let modelURL = ModelDiscovery.locate() {
            let runner = MLXLLMRunner(config: .init(modelDirectory: modelURL))
            self.pipeline = Pipeline(llm: runner)
            self.backend = .mlx(modelURL)
            // Warm the model on a detached task so the first user click is fast.
            Task.detached(priority: .userInitiated) {
                try? await runner.preload()
            }
        } else {
            self.pipeline = Pipeline()
            self.backend = .mock
        }
    }

    // MARK: - Explain

    func runExplain() {
        guard !explainIsRunning else { return }
        explainIsRunning = true
        explainStreaming = ""
        explainResult = nil
        explainError = nil

        let input = explainInput
        let question = explainQuestion.isEmpty ? nil : explainQuestion

        Task { @MainActor in
            do {
                let stream = pipeline.explainStream(rawOutput: input, question: question)
                var accumulated = ""
                for try await chunk in stream {
                    accumulated += chunk
                    explainStreaming = accumulated
                }
                explainResult = ResponseParser.parse(accumulated)
            } catch {
                explainError = error.localizedDescription
            }
            explainIsRunning = false
        }
    }

    // MARK: - Diagnose

    func runDiagnose() {
        guard !diagnoseIsRunning else { return }
        diagnoseIsRunning = true
        diagnoseStreaming = ""
        diagnoseResult = nil
        diagnoseError = nil
        diagnoseSnapshot = nil

        let symptom = selectedSymptom
        let pipeline = self.pipeline

        Task { @MainActor in
            do {
                let (snapshot, stream) = try pipeline.diagnoseStream(symptom: symptom)
                diagnoseSnapshot = snapshot
                var accumulated = ""
                for try await chunk in stream {
                    accumulated += chunk
                    diagnoseStreaming = accumulated
                }
                diagnoseResult = ResponseParser.parse(accumulated)
            } catch {
                diagnoseError = error.localizedDescription
            }
            diagnoseIsRunning = false
        }
    }

    // MARK: - Sample input

    static let sampleLSOF = """
COMMAND     PID  USER   FD   TYPE             DEVICE SIZE/OFF NODE NAME
Safari     5123 apple   45u  IPv4 0xabcd1234567890      0t0  TCP 192.168.1.24:52345->17.253.144.10:443 (ESTABLISHED)
Safari     5123 apple   46u  IPv4 0xabcd1234567891      0t0  TCP 192.168.1.24:52346->140.82.114.25:443 (ESTABLISHED)
rapportd    500 apple    5u  IPv4 0xabcd1234567800      0t0  TCP *:49152 (LISTEN)
sshd      78900 root     3u  IPv6 0xabcd12345678ff      0t0  TCP *:22 (LISTEN)
"""
}
