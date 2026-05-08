import XCTest
import SwiftDate
@testable import NewBudgetApp

final class RecurrenceCalculatorTests: XCTestCase {

  private let regionLA: Region = {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    return Region(calendar: cal, zone: cal.timeZone, locale: cal.locale ?? .current)
  }()

  func testWeeklyIntervalCountsFiveAnchoredMayFirst2026() throws {
    var c = DateComponents()
    c.calendar = regionLA.calendar
    c.timeZone = regionLA.timeZone
    c.year = 2026
    c.month = 5
    c.day = 1
    c.hour = 12
    let anchor = try XCTUnwrap(c.date)

    let window = DateUtility.monthBounds(year: 2026, month: 5, region: regionLA)
    let freq = Frequency(unit: .week, interval: 1)

    let n = RecurrenceCalculator.occurrenceCount(
      anchor: anchor,
      frequency: freq,
      windowStart: window.start,
      windowEnd: window.end,
      scheduleEnd: nil,
      archivedAt: nil,
      region: regionLA
    )

    XCTAssertEqual(n, 5)
  }

  func testArchivedMidMonth_truncatesTrailingOccurrences() throws {
    var c = DateComponents()
    c.calendar = regionLA.calendar
    c.timeZone = regionLA.timeZone
    c.year = 2026
    c.month = 5
    c.day = 1
    c.hour = 12
    let anchor = try XCTUnwrap(c.date)

    let window = DateUtility.monthBounds(year: 2026, month: 5, region: regionLA)
    let freq = Frequency(unit: .day, interval: 10)

    c.day = 15
    let archived = try XCTUnwrap(c.date)

    let n = RecurrenceCalculator.occurrenceCount(
      anchor: anchor,
      frequency: freq,
      windowStart: window.start,
      windowEnd: window.end,
      scheduleEnd: nil,
      archivedAt: archived,
      region: regionLA
    )

    XCTAssertEqual(n, 2)
  }

  func testFourteenDayCadenceHitsThreeTimesInJuly2026() throws {
    var c = DateComponents()
    c.calendar = regionLA.calendar
    c.timeZone = regionLA.timeZone
    c.year = 2026
    c.month = 7
    c.day = 3
    c.hour = 12
    let anchor = try XCTUnwrap(c.date)

    let window = DateUtility.monthBounds(year: 2026, month: 7, region: regionLA)

    let n = RecurrenceCalculator.occurrenceCount(
      anchor: anchor,
      frequency: Frequency(unit: .day, interval: 14),
      windowStart: window.start,
      windowEnd: window.end,
      scheduleEnd: nil,
      archivedAt: nil,
      region: regionLA
    )

    XCTAssertEqual(n, 3)
  }

  func testScheduleEndInclusiveAllowsLastPaidDay() throws {
    var c = DateComponents()
    c.calendar = regionLA.calendar
    c.timeZone = regionLA.timeZone
    c.year = 2026
    c.month = 7
    c.day = 1
    c.hour = 12
    let anchor = try XCTUnwrap(c.date)

    c.month = 7
    c.day = 22
    c.hour = 23
    c.minute = 59
    let scheduleEnd = try XCTUnwrap(c.date)

    let window = DateUtility.monthBounds(year: 2026, month: 7, region: regionLA)

    let n = RecurrenceCalculator.occurrenceCount(
      anchor: anchor,
      frequency: Frequency(unit: .day, interval: 7),
      windowStart: window.start,
      windowEnd: window.end,
      scheduleEnd: scheduleEnd,
      archivedAt: nil,
      region: regionLA
    )

    XCTAssertEqual(n, 4)
  }
}
