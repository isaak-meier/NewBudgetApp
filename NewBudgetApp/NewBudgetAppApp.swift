import SwiftData
import SwiftUI

@main
struct NewBudgetAppApp: App {
  private let modelContainer: ModelContainer
  private let budgetStore: BudgetStore
  private let budgetTimeline = BudgetTimelineController()
  private let colorMode = ColorModeController()

  init() {
    do {
      let container = try AppPersistentContainer.make()
      modelContainer = container
      budgetStore = BudgetStore(modelContext: container.mainContext)
    } catch {
      fatalError("Could not open SwiftData store: \(String(describing: error))")
    }
  }

  var body: some Scene {
    WindowGroup {
      RootTabView()
        .modelContainer(modelContainer)
        .environment(budgetStore)
        .environment(budgetTimeline)
        .environment(colorMode)
    }
  }
}
