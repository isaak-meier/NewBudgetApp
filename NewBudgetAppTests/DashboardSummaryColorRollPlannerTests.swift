import XCTest
@testable import NewBudgetApp

final class DashboardSummaryColorRollPlannerTests: XCTestCase {
  func testFinalColorsMatchRequirements() {
    let events = DashboardSummaryColorRollPlanner.makeEvents()

    XCTAssertEqual(lastColor(for: DashboardSummaryColorRollPlanner.incomeID, in: events), "#06D6A0")
    XCTAssertEqual(lastColor(for: DashboardSummaryColorRollPlanner.outgoingID, in: events), "#EF476F")
    XCTAssertEqual(lastColor(for: DashboardSummaryColorRollPlanner.surplusID, in: events), "#FFD166")
  }

  func testRowsSettleInRequiredOrder() {
    let events = DashboardSummaryColorRollPlanner.makeEvents()

    let incomeSettle = lastTime(for: DashboardSummaryColorRollPlanner.incomeID, in: events)
    let outgoingSettle = lastTime(for: DashboardSummaryColorRollPlanner.outgoingID, in: events)
    let surplusSettle = lastTime(for: DashboardSummaryColorRollPlanner.surplusID, in: events)

    XCTAssertLessThan(incomeSettle, outgoingSettle)
    XCTAssertLessThan(outgoingSettle, surplusSettle)
  }

  func testIntervalsDeceleratePerRow() {
    let events = DashboardSummaryColorRollPlanner.makeEvents()

    assertIntervalsIncreaseOrStayEqual(for: DashboardSummaryColorRollPlanner.incomeID, in: events)
    assertIntervalsIncreaseOrStayEqual(for: DashboardSummaryColorRollPlanner.outgoingID, in: events)
    assertIntervalsIncreaseOrStayEqual(for: DashboardSummaryColorRollPlanner.surplusID, in: events)
  }

  func testTotalDurationIsDeterministic() {
    let events = DashboardSummaryColorRollPlanner.makeEvents()
    let totalNanos = events.map(\.timeNanos).max() ?? 0
    XCTAssertEqual(totalNanos, 1_985_000_000)
  }

  private func lastColor(for rowID: String, in events: [DashboardSummaryColorRollPlanner.Event]) -> String? {
    events.last(where: { $0.id == rowID })?.hex
  }

  private func lastTime(for rowID: String, in events: [DashboardSummaryColorRollPlanner.Event]) -> UInt64 {
    events.last(where: { $0.id == rowID })?.timeNanos ?? 0
  }

  private func assertIntervalsIncreaseOrStayEqual(
    for rowID: String,
    in events: [DashboardSummaryColorRollPlanner.Event]
  ) {
    let rowEvents = events.filter { $0.id == rowID }.sorted { $0.timeNanos < $1.timeNanos }
    let deltas = zip(rowEvents, rowEvents.dropFirst()).map { $1.timeNanos - $0.timeNanos }
    XCTAssertFalse(deltas.isEmpty)
    for (current, next) in zip(deltas, deltas.dropFirst()) {
      XCTAssertLessThanOrEqual(current, next)
    }
  }
}
