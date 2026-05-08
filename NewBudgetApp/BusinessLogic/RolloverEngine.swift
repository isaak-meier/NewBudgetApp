import Foundation

// Rollover policy (v1):
// - Credits apply only to YearMonth values *after* the creation month → first credited month == YM(createdAt).next(...).
// - If archivedAt is set, forbid credits for ym >= YM(containing archivedAt).

struct EnvelopeRolloverInput: Sendable {
  var monthlyAllocation: Decimal
  var createdAt: Date
  var archivedAt: Date?
}

enum RolloverEngine {

  /// `true` if automatic credit fires when entering **`ym`**.
  static func shouldCreditMonth(
    _ ym: YearMonth,
    input: EnvelopeRolloverInput,
    calendar: Calendar
  ) -> Bool {
    let creation = YearMonth(containing: input.createdAt, calendar: calendar)
    let earliest = creation.nextMonth(calendar: calendar)
    guard ym >= earliest else {
      return false
    }

    if let archived = input.archivedAt {
      let archYM = YearMonth(containing: archived, calendar: calendar)
      if ym >= archYM {
        return false
      }
    }

    guard input.monthlyAllocation > .zero else { return false }
    return true
  }

  static func creditedBalanceAfterMonths(
    startingBalance balance: Decimal,
    input: EnvelopeRolloverInput,
    months: [YearMonth],
    calendar: Calendar
  ) -> Decimal {
    months.reduce(balance) { acc, ym in
      shouldCreditMonth(ym, input: input, calendar: calendar) ? acc + input.monthlyAllocation : acc
    }
  }
}
