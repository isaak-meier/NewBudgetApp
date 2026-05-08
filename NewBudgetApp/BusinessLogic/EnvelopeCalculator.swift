import Foundation
import SwiftDate

struct EnvelopeMonthBreakdown: Equatable {
  var opening: Decimal
  var allocated: Decimal
  var spent: Decimal
  var closing: Decimal
}

enum EnvelopeCalculator {

  /// Replays from `birth = YM(containing createdAt)` up to-but-excluding **`target`**, accumulating the same
  /// automatic credits/spends enforced by **`RolloverEngine`**. The returned tuple describes **target** alone.
  static func replay(
    for target: YearMonth,
    region: Region,
    createdAt: Date,
    archivedAt: Date?,
    monthlyAllocation: Decimal,
    transactions: [(Date, Decimal)],
    initialBalanceSeed: Decimal
  ) -> EnvelopeMonthBreakdown {
    let calendar = region.calendar

    let envelope = EnvelopeRolloverInput(
      monthlyAllocation: monthlyAllocation,
      createdAt: createdAt,
      archivedAt: archivedAt
    )

    let birth = YearMonth(containing: createdAt, calendar: calendar)
    precondition(target >= birth, "Cannot replay earlier than envelope birth month")

    var rolling = initialBalanceSeed

    var cursor = birth
    while cursor < target {
      rolling = Self.envelopeBalanceFor(
        month: cursor,
        opening: rolling,
        envelope: envelope,
        monthlyAllocation: monthlyAllocation,
        transactions: transactions,
        region: region
      )

      cursor = cursor.nextMonth(calendar: calendar)
    }

    let openingTarget = rolling
    let allocated = RolloverEngine.shouldCreditMonth(target, input: envelope, calendar: calendar)
      ? monthlyAllocation
      : .zero
    let spent = summarizeMonthSpending(for: target, transactions: transactions, region: region)
    let closing = openingTarget + allocated - spent

    return EnvelopeMonthBreakdown(
      opening: openingTarget,
      allocated: allocated,
      spent: spent,
      closing: closing
    )
  }

  private static func envelopeBalanceFor(
    month ym: YearMonth,
    opening: Decimal,
    envelope: EnvelopeRolloverInput,
    monthlyAllocation: Decimal,
    transactions: [(Date, Decimal)],
    region: Region
  ) -> Decimal {
    let calendar = region.calendar

    let allocated = RolloverEngine.shouldCreditMonth(ym, input: envelope, calendar: calendar)
      ? monthlyAllocation
      : .zero

    let spent = summarizeMonthSpending(for: ym, transactions: transactions, region: region)
    return opening + allocated - spent
  }

  private static func summarizeMonthSpending(
    for ym: YearMonth,
    transactions: [(Date, Decimal)],
    region: Region
  ) -> Decimal {
    let window = DateUtility.monthBounds(year: ym.year, month: ym.month, region: region)
    return transactions.reduce(Decimal.zero) { aggregate, tuple in
      guard tuple.0 >= window.start, tuple.0 <= window.end else { return aggregate }
      return aggregate + tuple.1
    }
  }
}
