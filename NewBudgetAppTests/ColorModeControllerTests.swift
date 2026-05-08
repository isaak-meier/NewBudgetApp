import XCTest
@testable import NewBudgetApp

@MainActor
final class ColorModeControllerTests: XCTestCase {
  func testStartsDisabledWhenNoStoredPreference() {
    let defaults = makeIsolatedDefaults()
    let subject = ColorModeController(defaults: defaults)
    XCTAssertFalse(subject.isEnabled)
  }

  func testEnabledStatePersistsAcrossInstances() {
    let defaults = makeIsolatedDefaults()
    let first = ColorModeController(defaults: defaults)
    first.isEnabled = true

    let second = ColorModeController(defaults: defaults)
    XCTAssertTrue(second.isEnabled)
  }

  func testCycleColorRotatesInPaletteOrder() {
    let defaults = makeIsolatedDefaults()
    let subject = ColorModeController(defaults: defaults)
    let key = "row-1"

    let first = subject.cycleColor(for: key)
    let second = subject.cycleColor(for: key)
    let third = subject.cycleColor(for: key)
    let fourth = subject.cycleColor(for: key)
    let fifth = subject.cycleColor(for: key)
    let sixth = subject.cycleColor(for: key)

    XCTAssertEqual(first, "#EF476F")
    XCTAssertEqual(second, "#FFD166")
    XCTAssertEqual(third, "#06D6A0")
    XCTAssertEqual(fourth, "#118AB2")
    XCTAssertEqual(fifth, "#073B4C")
    XCTAssertEqual(sixth, "#EF476F")
  }

  private func makeIsolatedDefaults() -> UserDefaults {
    let suiteName = "ColorModeControllerTests-\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defaults.removePersistentDomain(forName: suiteName)
    return defaults
  }
}

