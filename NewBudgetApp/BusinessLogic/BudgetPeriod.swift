import Foundation
import SwiftDate

/// High-level mode for how the user navigates and summarizes the budget (Dashboard + History).
enum BudgetPeriodKind: String, Codable, Sendable, CaseIterable, Identifiable {
  case calendarMonth
  case calendarWeek
  case payCycle

  var id: String { rawValue }

  var displayName: String {
    switch self {
    case .calendarMonth: return "Calendar month"
    case .calendarWeek: return "Calendar week"
    case .payCycle: return "Pay cycle"
    }
  }
}

/// Locale calendar week: identity is **`weekStart`** (`dateInterval(of: .weekOfYear).start`).
struct CalendarWeek: Hashable, Sendable, Comparable {
  var weekStart: Date

  static func < (lhs: CalendarWeek, rhs: CalendarWeek) -> Bool {
    lhs.weekStart < rhs.weekStart
  }

  static func containing(_ date: Date, region: Region) -> CalendarWeek {
    let c = region.calendar
    guard let interval = c.dateInterval(of: .weekOfYear, for: date) else {
      preconditionFailure("CalendarWeek.containing: missing week interval")
    }
    return CalendarWeek(weekStart: interval.start)
  }

  func bounds(region: Region) -> (start: Date, end: Date) {
    let c = region.calendar
    guard let interval = c.dateInterval(of: .weekOfYear, for: weekStart) else {
      preconditionFailure("CalendarWeek.bounds: missing week interval")
    }
    return (interval.start, interval.end.addingTimeInterval(-1))
  }

  func next(region: Region) -> CalendarWeek {
    let c = region.calendar
    guard let d = c.date(byAdding: .weekOfYear, value: 1, to: weekStart) else { return self }
    return CalendarWeek.containing(d, region: region)
  }

  func previous(region: Region) -> CalendarWeek {
    let c = region.calendar
    guard let d = c.date(byAdding: .weekOfYear, value: -1, to: weekStart) else { return self }
    return CalendarWeek.containing(d, region: region)
  }
}

/// One pay period: fixed **day-based** (or week-multiple) step from `anchor` (first pay boundary).
struct PayCyclePeriod: Hashable, Sendable, Comparable {
  /// User’s first pay date (or boundary); only day component matters after normalization.
  var anchor: Date
  /// Use `.day` (e.g. 14) or `.week` (e.g. 2) for bi‑weekly; other units fall back to day-length heuristics internally.
  var frequency: Frequency
  /// Zero-based period index such that `containing(date)` picks the correct index.
  var index: Int

  static func < (lhs: PayCyclePeriod, rhs: PayCyclePeriod) -> Bool {
    if lhs.anchor != rhs.anchor { return lhs.anchor < rhs.anchor }
    if lhs.frequency != rhs.frequency { return lhs.frequency.unit.rawValue < rhs.frequency.unit.rawValue }
    if lhs.frequency.interval != rhs.frequency.interval { return lhs.frequency.interval < rhs.frequency.interval }
    return lhs.index < rhs.index
  }

  static func index(containing date: Date, anchor: Date, frequency: Frequency, region: Region) -> Int {
    let cal = region.calendar
    let a = cal.startOfDay(for: anchor)
    let d = cal.startOfDay(for: date)
    let step = Self.stepDays(frequency: frequency, calendar: cal)
    guard step > 0 else { return 0 }
    let days = cal.dateComponents([.day], from: a, to: d).day ?? 0
    if days >= 0 {
      return days / step
    }
    return (days - (step - 1)) / step
  }

  static func containing(_ date: Date, anchor: Date, frequency: Frequency, region: Region) -> PayCyclePeriod {
    PayCyclePeriod(anchor: anchor, frequency: frequency, index: index(containing: date, anchor: anchor, frequency: frequency, region: region))
  }

  func start(region: Region) -> Date {
    let cal = region.calendar
    let a = cal.startOfDay(for: anchor)
    let step = Self.stepDays(frequency: frequency, calendar: cal)
    return cal.date(byAdding: .day, value: index * step, to: a) ?? a
  }

  func bounds(region: Region) -> (start: Date, end: Date) {
    let s = start(region: region)
    let cal = region.calendar
    let step = Self.stepDays(frequency: frequency, calendar: cal)
    let nextStart = cal.date(byAdding: .day, value: step, to: s) ?? s
    let end = nextStart.addingTimeInterval(-1)
    return (s, end)
  }

  func next(region: Region) -> PayCyclePeriod {
    PayCyclePeriod(anchor: anchor, frequency: frequency, index: index + 1)
  }

  func previous(region: Region) -> PayCyclePeriod {
    PayCyclePeriod(anchor: anchor, frequency: frequency, index: index - 1)
  }

  private static func stepDays(frequency: Frequency, calendar: Calendar) -> Int {
    switch frequency.unit {
    case .day:
      return max(1, frequency.interval)
    case .week:
      return max(1, 7 * frequency.interval)
    case .month:
      // Anchor-based calendar month step: approximate by stepping one month from an adjusted anchor — complex; use 30d fallback only when month mode is forced.
      return max(1, 30)
    case .year:
      return max(1, 365 * frequency.interval)
    }
  }
}

/// Concrete budget window the UI navigates (month, week, or pay cycle).
enum BudgetPeriod: Hashable, Sendable, Comparable {
  case month(YearMonth)
  case week(CalendarWeek)
  case payCycle(PayCyclePeriod)

  /// Stable ordering for navigation (uses **`.local`** region consistently).
  var orderingStart: Date {
    let r = Region.local
    switch self {
    case .month(let ym):
      return YearMonth.starting(year: ym.year, month: ym.month, calendar: r.calendar)
    case .week(let w):
      return w.weekStart
    case .payCycle(let p):
      return p.start(region: r)
    }
  }

  static func < (lhs: BudgetPeriod, rhs: BudgetPeriod) -> Bool {
    lhs.orderingStart < rhs.orderingStart
  }

  func bounds(region: Region) -> (start: Date, end: Date) {
    switch self {
    case .month(let ym):
      return DateUtility.monthBounds(year: ym.year, month: ym.month, region: region)
    case .week(let w):
      return w.bounds(region: region)
    case .payCycle(let p):
      return p.bounds(region: region)
    }
  }

  func next(region: Region) -> BudgetPeriod {
    switch self {
    case .month(let ym):
      return .month(ym.nextMonth(calendar: region.calendar))
    case .week(let w):
      return .week(w.next(region: region))
    case .payCycle(let p):
      return .payCycle(p.next(region: region))
    }
  }

  func previous(region: Region) -> BudgetPeriod {
    switch self {
    case .month(let ym):
      return .month(ym.previousMonth(calendar: region.calendar))
    case .week(let w):
      return .week(w.previous(region: region))
    case .payCycle(let p):
      return .payCycle(p.previous(region: region))
    }
  }

  /// Current period containing **now** (or `date`) for the given mode.
  static func containing(
    _ date: Date,
    kind: BudgetPeriodKind,
    payAnchor: Date,
    payFrequency: Frequency,
    region: Region
  ) -> BudgetPeriod {
    switch kind {
    case .calendarMonth:
      return .month(YearMonth(containing: date, calendar: region.calendar))
    case .calendarWeek:
      return .week(CalendarWeek.containing(date, region: region))
    case .payCycle:
      return .payCycle(PayCyclePeriod.containing(date, anchor: payAnchor, frequency: payFrequency, region: region))
    }
  }

  func displayTitle(region: Region = .current) -> String {
    let formatter = DateFormatter()
    formatter.locale = .current
    switch self {
    case .month(let ym):
      var c = DateComponents()
      c.calendar = region.calendar
      c.year = ym.year
      c.month = ym.month
      c.day = 1
      guard let d = c.date else { return "\(ym.year)" }
      formatter.setLocalizedDateFormatFromTemplate("MMMM yyyy")
      return formatter.string(from: d)
    case .week(let w):
      let (start, end) = w.bounds(region: region)
      let weekNum = region.calendar.component(.weekOfYear, from: start)
      formatter.setLocalizedDateFormatFromTemplate("MMM d")
      let f2 = DateFormatter()
      f2.locale = .current
      f2.setLocalizedDateFormatFromTemplate("MMM d, yyyy")
      return "Week \(weekNum) · \(formatter.string(from: start)) – \(f2.string(from: end))"
    case .payCycle(let p):
      let (start, end) = p.bounds(region: region)
      formatter.dateStyle = .medium
      formatter.timeStyle = .none
      return "Pay #\(p.index + 1) · \(formatter.string(from: start)) – \(formatter.string(from: end))"
    }
  }
}
