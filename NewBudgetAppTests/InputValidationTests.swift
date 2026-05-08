import XCTest
@testable import NewBudgetApp

final class InputValidationTests: XCTestCase {
  func testYearMonthClampsTooLowMonthToOne() {
    let yearMonth = YearMonth(year: 2026, month: 0)
    XCTAssertEqual(yearMonth.month, 1)
  }

  func testYearMonthClampsTooHighMonthToTwelve() {
    let yearMonth = YearMonth(year: 2026, month: 13)
    XCTAssertEqual(yearMonth.month, 12)
  }

  func testFrequencyDefaultsInvalidIntervalToOne() {
    let frequency = Frequency(unit: .month, interval: 0)
    XCTAssertEqual(frequency.interval, 1)
  }
}
