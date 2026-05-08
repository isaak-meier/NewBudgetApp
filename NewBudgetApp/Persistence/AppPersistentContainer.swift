import SwiftData

enum AppPersistentContainer {
  /// On-disk SwiftData stack for the shipped app.
  static func make() throws -> ModelContainer {
    let configuration = ModelConfiguration()
    return try ModelContainer(
      for: Envelope.self,
      EnvelopeTransaction.self,
      RecurringItem.self,
      OneOffIncome.self,
      configurations: configuration
    )
  }

  /// In-memory container for previews and tests.
  static func makeInMemory() throws -> ModelContainer {
    let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
    return try ModelContainer(
      for: Envelope.self,
      EnvelopeTransaction.self,
      RecurringItem.self,
      OneOffIncome.self,
      configurations: configuration
    )
  }
}
