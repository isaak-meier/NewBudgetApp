import XCTest
import SwiftDate
@testable import NewBudgetApp

final class MonthlyDashboardSummaryTests: XCTestCase {

  private lazy var region: Region = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return Region(calendar: calendar, zone: calendar.timeZone, locale: .current)
  }()

  func testHappyPathTotals() throws {
    var dc = DateComponents()
    dc.calendar = region.calendar
    dc.timeZone = region.timeZone
    dc.year = 2026
    dc.month = 7
    dc.day = 1
    dc.hour = 12
    let anchor = try XCTUnwrap(dc.date)

    let windowYM = YearMonth(year: 2026, month: 7)

    let recurringExpense = RecurringTransaction(
      name: "Rent-like",
      amount: 900,
      kind: .expense,
      anchor: anchor,
      frequency: Frequency(unit: .month, interval: 1),
      scheduleEnd: nil,
      archivedAt: nil
    )

    let recurringIncome = RecurringTransaction(
      name: "Pay",
      amount: 1_250,
      kind: .income,
      anchor: anchor,
      frequency: Frequency(unit: .month, interval: 1),
      scheduleEnd: nil,
      archivedAt: nil
    )

    dc.day = 20
    let bonusDate = try XCTUnwrap(dc.date)

    dc.day = 1
    dc.month = 6
    let envCreatedJune = try XCTUnwrap(dc.date)

    let summary = MonthlyDashboardSummaryCalculator.summarize(
      yearMonth: windowYM,
      region: region,
      recurring: [recurringExpense, recurringIncome],
      oneOffs: [(receivedAt: bonusDate, amount: 350)],
      envelopes: [(createdAt: envCreatedJune, archivedAt: nil, monthlyAllocation: 400)]
    )

    XCTAssertEqual(summary.recurringExpense, 900)
    XCTAssertEqual(summary.recurringIncome, 1250)
    XCTAssertEqual(summary.oneOffIncome, 350)
    XCTAssertEqual(summary.envelopePlans, 400)
    XCTAssertEqual(summary.surplus, 350 + 1250 - 900 - 400)
  }
}
