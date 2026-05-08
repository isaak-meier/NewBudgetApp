import SwiftData
import SwiftUI

struct RootTabView: View {
  @Environment(\.modelContext) private var modelContext
  @Environment(\.scenePhase) private var scenePhase

  var body: some View {
    TabView {
      DashboardView()
        .tabItem { Label("Budget", systemImage: "dollarsign.circle") }

      HistoryView()
        .tabItem { Label("History", systemImage: "clock") }

      SettingsView()
        .tabItem { Label("Settings", systemImage: "gearshape") }
    }
    .onAppear {
      RolloverCatchUp.performIfNeeded(modelContext)
    }
    .onChange(of: scenePhase) { _, phase in
      if phase == .active {
        RolloverCatchUp.performIfNeeded(modelContext)
      }
    }
  }
}
