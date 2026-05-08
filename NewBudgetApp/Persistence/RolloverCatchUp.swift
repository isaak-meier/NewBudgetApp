import Foundation
import OSLog
import SwiftData

/// Applies §6 lazy rollover: credits `monthlyAllocation` for each eligible calendar month since
/// `RolloverUserDefaults`, with per-envelope error logging (one bad row should not abort siblings).
enum RolloverCatchUp {

  @MainActor
  static func performIfNeeded(_ context: ModelContext) {
    let calendar = Calendar.current
    let nowYM = YearMonth(containing: Date(), calendar: calendar)
    let last = RolloverUserDefaults.load(calendar: calendar)

    do {
      guard let startYM = try resolveStartYearMonth(
        last: last,
        nowYM: nowYM,
        context: context,
        calendar: calendar
      ) else {
        return
      }

      guard startYM <= nowYM else { return }

      let months = Self.monthIndices(from: startYM, through: nowYM, calendar: calendar)

      try context.transaction {
        let envelopes = try context.fetch(FetchDescriptor<Envelope>())
        for envelope in envelopes {
          creditEnvelopeIfNeeded(envelope, months: months, calendar: calendar)
        }
      }

      RolloverUserDefaults.saveLastCompleted(nowYM)
    } catch {
      AppLogger.validation.error(
        "Rollover transaction failed: \(String(describing: error), privacy: .public)"
      )
    }
  }

  /// `nil` means “no rollover work” (includes “empty data, baseline month already persisted”).
  private static func resolveStartYearMonth(
    last: YearMonth?,
    nowYM: YearMonth,
    context: ModelContext,
    calendar: Calendar
  ) throws -> YearMonth? {
    if let last {
      return last.nextMonth(calendar: calendar)
    }

    let envelopes = try context.fetch(FetchDescriptor<Envelope>())
    guard !envelopes.isEmpty else {
      RolloverUserDefaults.saveLastCompleted(nowYM)
      return nil
    }

    return
      envelopes
      .map { YearMonth(containing: $0.createdAt, calendar: calendar).nextMonth(calendar: calendar) }
      .min() ?? nowYM
  }

  private static func creditEnvelopeIfNeeded(
    _ envelope: Envelope,
    months: [YearMonth],
    calendar: Calendar
  ) {
    let input = EnvelopeRolloverInput(
      monthlyAllocation: envelope.monthlyAllocation,
      createdAt: envelope.createdAt,
      archivedAt: envelope.archivedAt
    )

    for ym in months {
      guard RolloverEngine.shouldCreditMonth(ym, input: input, calendar: calendar) else { continue }
      envelope.balance += envelope.monthlyAllocation
    }
  }

  /// Same ordering as `BudgetCalendar.allYearMonths` (pure `Calendar`).
  private static func monthIndices(from start: YearMonth, through end: YearMonth, calendar: Calendar) -> [YearMonth] {
    var result: [YearMonth] = []
    var cursor = start
    while cursor <= end {
      result.append(cursor)
      cursor = cursor.nextMonth(calendar: calendar)
    }
    return result
  }
}
