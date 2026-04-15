import SwiftUI
import AppKit
import ClawAICore

struct SuggestionCardView: View {
    let suggestion: Suggestion

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(suggestion.title).font(.headline)
                Spacer()
                riskBadge
            }

            Text(suggestion.rationale)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            HStack(alignment: .top, spacing: 8) {
                Text(suggestion.command)
                    .font(.system(.body, design: .monospaced))
                    .textSelection(.enabled)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.black.opacity(0.06))
                    .cornerRadius(4)

                Button("Copy") {
                    let pb = NSPasteboard.general
                    pb.clearContents()
                    pb.setString(suggestion.command, forType: .string)
                }
                .buttonStyle(.bordered)
            }

            if let rollback = suggestion.rollback, !rollback.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.uturn.backward")
                        .foregroundStyle(.secondary)
                    Text("Rollback: \(rollback)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            }
        }
        .padding(12)
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.secondary.opacity(0.2))
        )
    }

    private var riskBadge: some View {
        let color: Color = {
            switch suggestion.risk {
            case .low:    return .green
            case .medium: return .orange
            case .high:   return .red
            }
        }()
        return Text(suggestion.risk.label)
            .font(.caption.bold())
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(color.opacity(0.18))
            .foregroundStyle(color)
            .cornerRadius(4)
    }
}
