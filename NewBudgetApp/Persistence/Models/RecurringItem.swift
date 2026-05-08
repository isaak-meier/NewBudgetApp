import Foundation
import SwiftData

@Model
final class RecurringItem {
  @Attribute(.unique) var id: UUID
  var name: String
  var amount: Decimal
  var kind: RecurringKind

  /// Persisted `Frequency.unit` (SwiftData-friendly).
  var frequencyUnitRawValue: String
  /// Persisted `Frequency.interval`.
  var frequencyInterval: Int

  var startDate: Date
  var endDate: Date?
  var createdAt: Date
  var archivedAt: Date?

  /// Spec-facing recurrence; backed by `frequencyUnitRawValue` + `frequencyInterval`.
  var frequency: Frequency {
    get {
      let unit = Frequency.Unit(rawValue: frequencyUnitRawValue) ?? .month
      return Frequency(unit: unit, interval: frequencyInterval)
    }
    set {
      frequencyUnitRawValue = newValue.unit.rawValue
      frequencyInterval = newValue.interval
    }
  }

  init(
    id: UUID = UUID(),
    name: String,
    amount: Decimal,
    kind: RecurringKind,
    frequency: Frequency,
    startDate: Date,
    endDate: Date? = nil,
    createdAt: Date = .now,
    archivedAt: Date? = nil
  ) {
    self.id = id
    self.name = name
    self.amount = amount
    self.kind = kind
    self.frequencyUnitRawValue = frequency.unit.rawValue
    self.frequencyInterval = frequency.interval
    self.startDate = startDate
    self.endDate = endDate
    self.createdAt = createdAt
    self.archivedAt = archivedAt
  }
}
