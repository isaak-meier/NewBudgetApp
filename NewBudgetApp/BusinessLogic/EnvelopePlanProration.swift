import Foundation
import SwiftDate

/// Converts stored **monthly** envelope allocations into amounts that apply to an arbitrary **[start, end]** window (multi‑month overlap uses partial months).
enum EnvelopePlanProration {
  static func proratedAllocation(
    monthlyAllocation: Decimal,
    createdAt: Date,
    archivedAt: Date?,
    windowStart: Date,
    windowEnd: Date,
    region: Region
  ) -> Decimal {
    let cal = region.calendar
    let lifeStart = cal.startOfDay(for: createdAt)
    let lifeEnd = archivedAt.map { cal.startOfDay(for: $0) } ?? .distantFuture
    let w0 = max(cal.startOfDay(for: windowStart), lifeStart)
    let w1 = min(windowEnd, lifeEnd)
    guard w0 <= w1 else { return .zero }

    var total = Decimal.zero
    var monthCursor = YearMonth(containing: w0, calendar: cal)

    while true {
      let mb = DateUtility.monthBounds(year: monthCursor.year, month: monthCursor.month, region: region)
      let daysInMonth = cal.range(of: .day, in: .month, for: mb.start)?.count ?? 30

      let segStart = max(w0, mb.start)
      let segEnd = min(w1, mb.end)
      if segStart <= segEnd {
        let ymActive = envelopeActiveInSummaryMonth(
          createdAt: createdAt,
          archivedAt: archivedAt,
          summaryMonth: monthCursor,
          calendar: cal
        )
        if ymActive, daysInMonth > 0 {
          let days = inclusiveDayCount(from: segStart, through: segEnd, calendar: cal)
          let fraction = Decimal(days) / Decimal(daysInMonth)
          total += monthlyAllocation * fraction
        }
      }

      if mb.end >= w1 { break }
      monthCursor = monthCursor.nextMonth(calendar: cal)
      if monthCursor.year > 5000 { break }
    }

    return total
  }

  /// Same rules as `MonthlyDashboardSummaryCalculator` “active in month” for envelope rows.
  private static func envelopeActiveInSummaryMonth(
    createdAt: Date,
    archivedAt: Date?,
    summaryMonth: YearMonth,
    calendar: Calendar
  ) -> Bool {
    let createdYM = YearMonth(containing: createdAt, calendar: calendar)
    guard summaryMonth.year > createdYM.year
      || (summaryMonth.year == createdYM.year && summaryMonth.month >= createdYM.month)
    else {
      return false
    }
    if let archivedAt {
      let archivedYM = YearMonth(containing: archivedAt, calendar: calendar)
      guard summaryMonth.year < archivedYM.year
        || (summaryMonth.year == archivedYM.year && summaryMonth.month <= archivedYM.month)
      else {
        return false
      }
    }
    return true
  }

  private static func inclusiveDayCount(from a: Date, through b: Date, calendar: Calendar) -> Int {
    let da = calendar.startOfDay(for: a)
    let db = calendar.startOfDay(for: b)
    let days = calendar.dateComponents([.day], from: da, to: db).day ?? 0
    return days + 1
  }
}
