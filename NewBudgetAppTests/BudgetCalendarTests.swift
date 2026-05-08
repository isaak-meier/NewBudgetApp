import XCTest
import SwiftDate
@testable import NewBudgetApp

final class BudgetCalendarTests: XCTestCase {

  func testMonthBounds_calendarGregorian_laMay2026() throws {
    let cal = Calendar(identifier: .gregorian)
    var localeCal = cal
    localeCal.timeZone = TimeZone(identifier: "America/Los_Angeles")!

    let region = Region(calendar: localeCal, zone: localeCal.timeZone, locale: localeCal.locale ?? .current)
    let bounds = DateUtility.monthBounds(year: 2026, month: 5, region: region)

    var comp = DateComponents()
    comp.calendar = localeCal
    comp.timeZone = localeCal.timeZone
    comp.year = 2026
    comp.month = 5
    comp.day = 1
    comp.hour = 0
    comp.minute = 0
    comp.second = 0
    let expectedStart = try XCTUnwrap(comp.date)

    comp.month = 6
    comp.day = 1
    let june1 = try XCTUnwrap(comp.date)
    let expectedEnd = try XCTUnwrap(localeCal.date(byAdding: .second, value: -1, to: june1))

    XCTAssertEqual(bounds.start, expectedStart)
    XCTAssertEqual(bounds.end, expectedEnd)
  }

  func testYearMonth_initFromDate_roundTrip() {
    let cal = Calendar(identifier: .gregorian)
    var comp = DateComponents()
    comp.calendar = cal
    comp.timeZone = cal.timeZone
    comp.year = 2028
    comp.month = 2
    comp.day = 29
    let date = comp.date!

    XCTAssertEqual(YearMonth(year: 2028, month: 2), YearMonth(containing: date, calendar: cal))
  }
}
