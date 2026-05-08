import Foundation
import SwiftDate

struct RecurringCalculationInput: Sendable {
  var name: String
  var amount: Decimal
  var kind: RecurringKind
  var anchor: Date
  var frequency: Frequency
  var scheduleEnd: Date?
  var archivedAt: Date?
}

struct MonthlyDashboardSummary: Equatable {
  var recurringIncome: Decimal
  var recurringExpense: Decimal
  var oneOffIncome: Decimal
  var envelopePlans: Decimal

  var expectedIncome: Decimal { recurringIncome + oneOffIncome }
  var expectedOutgoing: Decimal { recurringExpense + envelopePlans }
  var surplus: Decimal { expectedIncome - expectedOutgoing }
}

enum MonthlyDashboardSummaryCalculator {
  static func summarize(
    yearMonth: YearMonth,
    region: Region,
    recurring: [RecurringCalculationInput],
    oneOffs: [(receivedAt: Date, amount: Decimal)],
    envelopes: [(createdAt: Date, archivedAt: Date?, monthlyAllocation: Decimal)]
  ) -> MonthlyDashboardSummary {
    let window = DateUtility.monthBounds(year: yearMonth.year, month: yearMonth.month, region: region)
    return summarize(
      window: window,
      region: region,
      recurring: recurring,
      oneOffs: oneOffs,
      envelopes: envelopes
    )
  }

  /// Aggregate expected income/outgoing for any bounded window (month, week, pay cycle, custom range).
  static func summarize(
    window: (start: Date, end: Date),
    region: Region,
    recurring: [RecurringCalculationInput],
    oneOffs: [(receivedAt: Date, amount: Decimal)],
    envelopes: [(createdAt: Date, archivedAt: Date?, monthlyAllocation: Decimal)]
  ) -> MonthlyDashboardSummary {
    var recurringIncome = Decimal.zero
    var recurringExpense = Decimal.zero

    for item in recurring {
      let hits = RecurrenceCalculator.occurrenceCount(
        anchor: item.anchor,
        frequency: item.frequency,
        windowStart: window.start,
        windowEnd: window.end,
        scheduleEnd: item.scheduleEnd,
        archivedAt: item.archivedAt,
        region: region
      )

      let magnitude = item.amount * Decimal(hits)
      switch item.kind {
      case .income:
        recurringIncome += magnitude
      case .expense:
        recurringExpense += magnitude
      }
    }

    let oneOffIncome = oneOffs.reduce(Decimal.zero) { acc, tuple in
      guard tuple.receivedAt >= window.start, tuple.receivedAt <= window.end else { return acc }
      return acc + tuple.amount
    }

    let envelopePlans: Decimal
    if let ym = Self.exactCalendarMonth(ifWindow: window, region: region) {
      envelopePlans = Self.fullMonthEnvelopePlanSum(
        yearMonth: ym,
        region: region,
        envelopes: envelopes
      )
    } else {
      envelopePlans = envelopes.reduce(Decimal.zero) { acc, envelope in
        acc + EnvelopePlanProration.proratedAllocation(
          monthlyAllocation: envelope.monthlyAllocation,
          createdAt: envelope.createdAt,
          archivedAt: envelope.archivedAt,
          windowStart: window.start,
          windowEnd: window.end,
          region: region
        )
      }
    }

    return MonthlyDashboardSummary(
      recurringIncome: recurringIncome,
      recurringExpense: recurringExpense,
      oneOffIncome: oneOffIncome,
      envelopePlans: envelopePlans
    )
  }

  /// When the window is exactly **[monthStart, monthEnd]** for some calendar month, envelope plans match the design spec (full monthly allocation if “active in M”).
  private static func exactCalendarMonth(
    ifWindow window: (start: Date, end: Date),
    region: Region
  ) -> YearMonth? {
    let ym = YearMonth(containing: window.start, calendar: region.calendar)
    let b = DateUtility.monthBounds(year: ym.year, month: ym.month, region: region)
    let ds = abs(window.start.timeIntervalSince(b.start))
    let de = abs(window.end.timeIntervalSince(b.end))
    return (ds < 2 && de < 2) ? ym : nil
  }

  private static func fullMonthEnvelopePlanSum(
    yearMonth: YearMonth,
    region: Region,
    envelopes: [(createdAt: Date, archivedAt: Date?, monthlyAllocation: Decimal)]
  ) -> Decimal {
    let calendar = region.calendar
    return envelopes.reduce(Decimal.zero) { acc, envelope in
      let createdYM = YearMonth(containing: envelope.createdAt, calendar: calendar)
      let active: Bool = {
        guard yearMonth.year > createdYM.year
          || (yearMonth.year == createdYM.year && yearMonth.month >= createdYM.month)
        else {
          return false
        }

        if let archived = envelope.archivedAt {
          let archivedYM = YearMonth(containing: archived, calendar: calendar)
          guard yearMonth.year < archivedYM.year
            || (yearMonth.year == archivedYM.year && yearMonth.month <= archivedYM.month)
          else {
            return false
          }
        }

        return true
      }()

      return active ? acc + envelope.monthlyAllocation : acc
    }
  }
}
