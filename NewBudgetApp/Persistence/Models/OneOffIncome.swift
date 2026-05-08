import Foundation
import SwiftData

@Model
final class OneOffIncome {
  @Attribute(.unique) var id: UUID
  var name: String
  var amount: Decimal
  var receivedAt: Date

  init(
    id: UUID = UUID(),
    name: String,
    amount: Decimal,
    receivedAt: Date
  ) {
    self.id = id
    self.name = name
    self.amount = amount
    self.receivedAt = receivedAt
  }
}
