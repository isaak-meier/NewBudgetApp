import Foundation
import OSLog

struct YearMonth: Hashable, Comparable, Sendable {
  var year: Int
  var month: Int

  static func < (lhs: YearMonth, rhs: YearMonth) -> Bool {
    if lhs.year != rhs.year { return lhs.year < rhs.year }
    return lhs.month < rhs.month
  }

  /// First instant of `(year, month)` in the supplied calendar and its time zone.
  static func starting(year: Int, month: Int, calendar: Calendar) -> Date {
    var c = DateComponents()
    c.calendar = calendar
    c.timeZone = calendar.timeZone
    c.year = year
    c.month = month
    c.day = 1
    c.hour = 0
    c.minute = 0
    c.second = 0
    guard let d = calendar.date(from: c) else {
      preconditionFailure("YearMonth.starting: invalid \(year)-\(month) for calendar")
    }
    return d
  }

  init(containing date: Date, calendar: Calendar) {
    let y = calendar.component(.year, from: date)
    let m = calendar.component(.month, from: date)
    self.init(year: y, month: m)
  }

  func nextMonth(calendar: Calendar) -> YearMonth {
    let d = Self.starting(year: year, month: month, calendar: calendar)
    guard let bumped = calendar.date(byAdding: .month, value: 1, to: d) else {
      preconditionFailure("YearMonth.nextMonth: calendar advancement failed")
    }
    return YearMonth(containing: bumped, calendar: calendar)
  }

  func previousMonth(calendar: Calendar) -> YearMonth {
    let d = Self.starting(year: year, month: month, calendar: calendar)
    guard let bumped = calendar.date(byAdding: .month, value: -1, to: d) else {
      preconditionFailure("YearMonth.previousMonth: calendar advancement failed")
    }
    return YearMonth(containing: bumped, calendar: calendar)
  }

  init(year: Int, month: Int) {
    if !(1...12).contains(month) {
      AppLogger.validation.error(
        "Invalid YearMonth month \(month, privacy: .public). Clamping to valid range."
      )
    }
    self.year = year
    self.month = max(1, min(12, month))
  }
}
