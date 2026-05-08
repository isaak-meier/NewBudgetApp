import Foundation
import SwiftData

@Model
final class Envelope {
  @Attribute(.unique) var id: UUID
  var name: String
  var monthlyAllocation: Decimal
  var balance: Decimal
  var colorHex: String
  var createdAt: Date
  var archivedAt: Date?

  @Relationship(deleteRule: .cascade, inverse: \EnvelopeTransaction.envelope)
  var transactions: [EnvelopeTransaction]

  init(
    id: UUID = UUID(),
    name: String,
    monthlyAllocation: Decimal,
    balance: Decimal? = nil,
    colorHex: String,
    createdAt: Date = .now,
    archivedAt: Date? = nil,
    transactions: [EnvelopeTransaction] = []
  ) {
    self.id = id
    self.name = name
    self.monthlyAllocation = monthlyAllocation
    self.balance = balance ?? .zero
    self.colorHex = colorHex
    self.createdAt = createdAt
    self.archivedAt = archivedAt
    self.transactions = transactions
  }

  /// Whether this envelope counts toward dashboards / lists for calendar month `ym` (spec §5).
  func isActive(in ym: YearMonth, calendar: Calendar) -> Bool {
    let createdYM = YearMonth(containing: createdAt, calendar: calendar)
    guard ym.year > createdYM.year || (ym.year == createdYM.year && ym.month >= createdYM.month) else {
      return false
    }
    if let archivedAt {
      let archYM = YearMonth(containing: archivedAt, calendar: calendar)
      guard ym.year < archYM.year || (ym.year == archYM.year && ym.month <= archYM.month) else {
        return false
      }
    }
    return true
  }

  /// Whether this envelope’s lifetime overlaps **`[windowStart, windowEnd]`** (used for week / pay-cycle rows).
  func intersects(windowStart: Date, windowEnd: Date, calendar: Calendar) -> Bool {
    let lifeEnd = archivedAt ?? .distantFuture
    return !(lifeEnd < windowStart || createdAt > windowEnd)
  }
}
