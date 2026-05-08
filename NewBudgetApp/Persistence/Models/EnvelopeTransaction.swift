import Foundation
import SwiftData

@Model
final class EnvelopeTransaction {
  @Attribute(.unique) var id: UUID
  var amount: Decimal
  var note: String?
  var occurredAt: Date

  var envelope: Envelope?

  init(
    id: UUID = UUID(),
    amount: Decimal,
    note: String? = nil,
    occurredAt: Date = .now,
    envelope: Envelope? = nil
  ) {
    self.id = id
    self.amount = amount
    self.note = note
    self.occurredAt = occurredAt
    self.envelope = envelope
  }
}
