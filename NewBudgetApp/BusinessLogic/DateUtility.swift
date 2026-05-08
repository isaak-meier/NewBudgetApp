import Foundation
import SwiftDate

enum DateUtility {
  /// Library-backed façade: SwiftDate `Region` + calendar for spec-aligned month bounds.
  static func monthBounds(year: Int, month: Int, region: Region = .current) -> (start: Date, end: Date) {
    let calendar = region.calendar
    let start = YearMonth.starting(year: year, month: month, calendar: calendar)
    let ym = YearMonth(year: year, month: month)
    let next = ym.nextMonth(calendar: calendar)
    let nextStart = YearMonth.starting(year: next.year, month: next.month, calendar: calendar)
    guard let end = calendar.date(byAdding: .second, value: -1, to: nextStart) else {
      preconditionFailure("DateUtility.monthBounds: end of month failed")
    }
    return (start, end)
  }

  static func yearMonth(containing date: Date, region: Region = .current) -> YearMonth {
    YearMonth(containing: date, calendar: region.calendar)
  }

  static func allYearMonths(from start: YearMonth, through end: YearMonth, calendar: Calendar) -> [YearMonth] {
    var out: [YearMonth] = []
    var cursor = start
    while cursor <= end {
      out.append(cursor)
      cursor = cursor.nextMonth(calendar: calendar)
    }
    return out
  }
}
