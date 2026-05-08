import XCTest
import SwiftDate
@testable import NewBudgetApp

final class EnvelopeCalculatorTests: XCTestCase {

  private lazy var utc: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(secondsFromGMT: 0)!
    return c
  }()

  private lazy var region: Region = Region(calendar: utc, zone: utc.timeZone, locale: .current)

  private func make(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
    var dc = DateComponents()
    dc.calendar = utc
    dc.timeZone = utc.timeZone
    dc.year = year
    dc.month = month
    dc.day = day
    dc.hour = hour
    return utc.date(from: dc)!
  }

  func testFebruaryOpeningKeepsJanuarySeedAddsAllocation() {
    let created = make(2026, 1, 15)

    let result = EnvelopeCalculator.replay(
      for: YearMonth(year: 2026, month: 2),
      region: region,
      createdAt: created,
      archivedAt: nil,
      monthlyAllocation: 100,
      transactions: [],
      initialBalanceSeed: 10
    )

    XCTAssertEqual(result.opening, 10)
    XCTAssertEqual(result.allocated, 100)
    XCTAssertEqual(result.spent, 0)
    XCTAssertEqual(result.closing, 110)
  }

  func testMarchBalancesAfterFebruaryCreditAndSpend() {
    let created = make(2026, 1, 10)
    let februarySpend = make(2026, 2, 18)

    let breakdown = EnvelopeCalculator.replay(
      for: YearMonth(year: 2026, month: 3),
      region: region,
      createdAt: created,
      archivedAt: nil,
      monthlyAllocation: 50,
      transactions: [(februarySpend, 25)],
      initialBalanceSeed: 0
    )

    XCTAssertEqual(breakdown.opening, 25)
    XCTAssertEqual(breakdown.allocated, 50)
    XCTAssertEqual(breakdown.spent, 0)
    XCTAssertEqual(breakdown.closing, 75)
  }

  func testMarchSubtractsSpendHappeningInsideMarch() {
    let created = make(2026, 2, 15)
    let spend = make(2026, 3, 9)

    let breakdown = EnvelopeCalculator.replay(
      for: YearMonth(year: 2026, month: 3),
      region: region,
      createdAt: created,
      archivedAt: nil,
      monthlyAllocation: 40,
      transactions: [(spend, 37)],
      initialBalanceSeed: 0
    )

    XCTAssertEqual(breakdown.opening, 0)
    XCTAssertEqual(breakdown.allocated, 40)
    XCTAssertEqual(breakdown.spent, 37)
    XCTAssertEqual(breakdown.closing, 3)
  }
}
