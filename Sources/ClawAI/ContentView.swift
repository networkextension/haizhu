import SwiftUI
import ClawAICore

struct ContentView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        NavigationSplitView {
            VStack(alignment: .leading, spacing: 0) {
                List(AppState.Tab.allCases, selection: $state.selectedTab) { tab in
                    Label(tab.rawValue, systemImage: tab.systemImage)
                        .tag(tab)
                }
                .listStyle(.sidebar)

                Divider()
                HStack(spacing: 6) {
                    Image(systemName: state.backend == .mock ? "moon" : "cpu")
                        .foregroundStyle(.secondary)
                    Text(state.backend.label)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
            .navigationTitle("ClawAI")
            .frame(minWidth: 200)
        } detail: {
            switch state.selectedTab {
            case .explain:  ExplainView()
            case .diagnose: DiagnoseView()
            case .suggest:  SuggestView()
            }
        }
    }
}

#Preview {
    ContentView().environmentObject(AppState())
}
