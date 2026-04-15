import SwiftUI
import ClawAICore

struct ContentView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        NavigationSplitView {
            List(AppState.Tab.allCases, selection: $state.selectedTab) { tab in
                Label(tab.rawValue, systemImage: tab.systemImage)
                    .tag(tab)
            }
            .listStyle(.sidebar)
            .navigationTitle("ClawAI")
            .frame(minWidth: 180)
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
