import Foundation
import Observation
import SwiftData
import SwiftDate

/// Row for History: full month replay when **`BudgetPeriod.month`**, otherwise prorated plan + spend in window.
struct EnvelopeHistoryEntry {
  var envelopeName: String
  var opening: Decimal?
  var allocated: Decimal
  var spent: Decimal
  var closing: Decimal?
}

/// Bridges SwiftData models into `BusinessLogic` calculators — no SwiftUI.
@Observable
@MainActor
final class BudgetStore {
  private let modelContext: ModelContext

  private var region: Region { .local }

  init(modelContext: ModelContext) {
    self.modelContext = modelContext
  }

  func dashboardSummary(period: BudgetPeriod) -> MonthlyDashboardSummary {
    let window = period.bounds(region: region)
    let recurring = (try? modelContext.fetch(FetchDescriptor<RecurringItem>())) ?? []
    let oneOffs = (try? modelContext.fetch(FetchDescriptor<OneOffIncome>())) ?? []
    let envelopes = (try? modelContext.fetch(FetchDescriptor<Envelope>())) ?? []

    let inputs = recurring.map { item in
      RecurringCalculationInput(
        name: item.name,
        amount: item.amount,
        kind: item.kind,
        anchor: item.startDate,
        frequency: item.frequency,
        scheduleEnd: item.endDate,
        archivedAt: item.archivedAt
      )
    }

    let oneOffTuples = oneOffs.map { ($0.receivedAt, $0.amount) }
    let envelopeTuples = envelopes.map { ($0.createdAt, $0.archivedAt, $0.monthlyAllocation) }

    return MonthlyDashboardSummaryCalculator.summarize(
      window: window,
      region: region,
      recurring: inputs,
      oneOffs: oneOffTuples,
      envelopes: envelopeTuples
    )
  }

  /// Planned envelope allocation for **`period`** (full month row when in calendar-month mode; prorated for week/pay).
  func plannedEnvelopeAllocation(envelope: Envelope, period: BudgetPeriod) -> Decimal {
    switch period {
    case .month(let ym):
      return envelope.isActive(in: ym, calendar: region.calendar) ? envelope.monthlyAllocation : .zero
    default:
      let w = period.bounds(region: region)
      return EnvelopePlanProration.proratedAllocation(
        monthlyAllocation: envelope.monthlyAllocation,
        createdAt: envelope.createdAt,
        archivedAt: envelope.archivedAt,
        windowStart: w.start,
        windowEnd: w.end,
        region: region
      )
    }
  }

  /// Sum of transaction **amounts** in **`period`** bounds.
  func spentInPeriod(envelope: Envelope, period: BudgetPeriod) -> Decimal {
    let window = period.bounds(region: region)
    return envelope.transactions.reduce(Decimal.zero) { sum, txn in
      guard txn.occurredAt >= window.start, txn.occurredAt <= window.end else { return sum }
      return sum + txn.amount
    }
  }

  func history(for period: BudgetPeriod) -> [EnvelopeHistoryEntry] {
    let descriptor = FetchDescriptor<Envelope>(
      sortBy: [SortDescriptor(\.name, order: .forward)]
    )
    let envelopes = (try? modelContext.fetch(descriptor)) ?? []
    let window = period.bounds(region: region)

    switch period {
    case .month(let ym):
      return envelopes.compactMap { envelope in
        let birth = YearMonth(containing: envelope.createdAt, calendar: region.calendar)
        guard ym >= birth else { return nil }
        let txs = envelope.transactions.map { ($0.occurredAt, $0.amount) }
        let breakdown = EnvelopeCalculator.replay(
          for: ym,
          region: region,
          createdAt: envelope.createdAt,
          archivedAt: envelope.archivedAt,
          monthlyAllocation: envelope.monthlyAllocation,
          transactions: txs,
          initialBalanceSeed: Decimal.zero
        )
        return EnvelopeHistoryEntry(
          envelopeName: envelope.name,
          opening: breakdown.opening,
          allocated: breakdown.allocated,
          spent: breakdown.spent,
          closing: breakdown.closing
        )
      }
    default:
      return envelopes.compactMap { envelope in
        guard envelope.intersects(
          windowStart: window.start,
          windowEnd: window.end,
          calendar: region.calendar
        ) else { return nil }

        let spent = spentInPeriod(envelope: envelope, period: period)
        let allocated = EnvelopePlanProration.proratedAllocation(
          monthlyAllocation: envelope.monthlyAllocation,
          createdAt: envelope.createdAt,
          archivedAt: envelope.archivedAt,
          windowStart: window.start,
          windowEnd: window.end,
          region: region
        )
        return EnvelopeHistoryEntry(
          envelopeName: envelope.name,
          opening: nil,
          allocated: allocated,
          spent: spent,
          closing: nil
        )
      }
    }
  }

  func deleteEnvelope(_ envelope: Envelope) throws {
    modelContext.delete(envelope)
    try modelContext.save()
  }

  func deleteRecurringItem(_ item: RecurringItem) throws {
    modelContext.delete(item)
    try modelContext.save()
  }

  func deleteOneOffIncome(_ income: OneOffIncome) throws {
    modelContext.delete(income)
    try modelContext.save()
  }

  /// Destroys all persisted budget rows and clears rollover bookkeeping.
  func deleteAll() throws {
    try deleteAllEntities(RecurringItem.self)
    try deleteAllEntities(OneOffIncome.self)
    try deleteAllEntities(Envelope.self)
    try modelContext.save()
    RolloverUserDefaults.clearLastCompleted()
  }

  private func deleteAllEntities<T: PersistentModel>(_ type: T.Type) throws {
    let found = try modelContext.fetch(FetchDescriptor<T>())
    for entity in found {
      modelContext.delete(entity)
    }
  }
}
