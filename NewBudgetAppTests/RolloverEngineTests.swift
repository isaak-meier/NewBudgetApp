import XCTest
@testable import NewBudgetApp

final class RolloverEngineTests: XCTestCase {

  private lazy var utc: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(secondsFromGMT: 0)!
    return c
  }()

  private func make(_ y: Int, _ m: Int, _ d: Int, hour: Int = 12) -> Date {
    var dc = DateComponents()
    dc.calendar = utc
    dc.timeZone = utc.timeZone
    dc.year = y
    dc.month = m
    dc.day = d
    dc.hour = hour
    return utc.date(from: dc)!
  }

  func testCreditsStartMonthAfterCreation() {
    let created = make(2026, 3, 10, hour: 15)

    let input = EnvelopeRolloverInput(monthlyAllocation: 100, createdAt: created, archivedAt: nil)

    let march = YearMonth(year: 2026, month: 3)
    let april = YearMonth(year: 2026, month: 4)

    XCTAssertFalse(RolloverEngine.shouldCreditMonth(march, input: input, calendar: utc))
    XCTAssertTrue(RolloverEngine.shouldCreditMonth(april, input: input, calendar: utc))
  }

  func testTwoExplicitMonthsDoubleAllocation() {
    let created = make(2026, 1, 15)
    let input = EnvelopeRolloverInput(monthlyAllocation: 40, createdAt: created, archivedAt: nil)

    let feb = YearMonth(year: 2026, month: 2)
    let mar = YearMonth(year: 2026, month: 3)

    let newBalance = RolloverEngine.creditedBalanceAfterMonths(
      startingBalance: 5,
      input: input,
      months: [feb, mar],
      calendar: utc
    )

    XCTAssertEqual(newBalance, 85)
  }

  func testArchivingBlocksArchiveMonthForward() {
    let created = make(2026, 1, 5)
    let archived = make(2026, 6, 10, hour: 9)

    let input = EnvelopeRolloverInput(monthlyAllocation: 25, createdAt: created, archivedAt: archived)

    let may = YearMonth(year: 2026, month: 5)
    let june = YearMonth(year: 2026, month: 6)
    let july = YearMonth(year: 2026, month: 7)

    XCTAssertTrue(RolloverEngine.shouldCreditMonth(may, input: input, calendar: utc))
    XCTAssertFalse(RolloverEngine.shouldCreditMonth(june, input: input, calendar: utc))
    XCTAssertFalse(RolloverEngine.shouldCreditMonth(july, input: input, calendar: utc))
  }
}
