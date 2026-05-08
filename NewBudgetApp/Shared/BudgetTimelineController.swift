import Foundation
import Observation
import SwiftDate

/// Persisted preferences + current **`BudgetPeriod`** selection for Dashboard / History.
@Observable
@MainActor
final class BudgetTimelineController {
  private let maxNavigationOffset = 12

  private enum Keys {
    static let kind = "budgetTimeline.periodKind"
    static let payAnchor = "budgetTimeline.payAnchor"
    static let payUnit = "budgetTimeline.payFrequency.unit"
    static let payInterval = "budgetTimeline.payFrequency.interval"
  }

  private let defaults = UserDefaults.standard

  var kind: BudgetPeriodKind {
    didSet {
      defaults.set(kind.rawValue, forKey: Keys.kind)
      syncPeriodToToday()
    }
  }

  /// First pay boundary (normalized when saved). Only used when **`kind == .payCycle`**.
  var payAnchor: Date {
    didSet {
      defaults.set(payAnchor.timeIntervalSince1970, forKey: Keys.payAnchor)
      if kind == .payCycle {
        syncPeriodToToday()
      }
    }
  }

  /// Typically `Frequency(unit: .day, interval: 14)` for biweekly pay.
  var payFrequency: Frequency {
    didSet {
      defaults.set(payFrequency.unit.rawValue, forKey: Keys.payUnit)
      defaults.set(payFrequency.interval, forKey: Keys.payInterval)
      if kind == .payCycle {
        syncPeriodToToday()
      }
    }
  }

  var period: BudgetPeriod

  private let region: Region

  init(region: Region = .local) {
    self.region = region
    let loadedKind: BudgetPeriodKind
    if let raw = defaults.string(forKey: Keys.kind),
       let k = BudgetPeriodKind(rawValue: raw) {
      loadedKind = k
    } else {
      loadedKind = .calendarMonth
    }
    let anchorTI = defaults.object(forKey: Keys.payAnchor) as? TimeInterval
    let loadedAnchor = anchorTI.map { Date(timeIntervalSince1970: $0) } ?? Date()
    let unitRaw = defaults.string(forKey: Keys.payUnit)
    let unit = Frequency.Unit(rawValue: unitRaw ?? "") ?? .day
    let interval = defaults.object(forKey: Keys.payInterval) as? Int ?? 14
    let loadedFreq = Frequency(unit: unit, interval: max(1, interval))

    kind = loadedKind
    payAnchor = loadedAnchor
    payFrequency = loadedFreq
    period = BudgetPeriod.containing(
      Date(),
      kind: loadedKind,
      payAnchor: loadedAnchor,
      payFrequency: loadedFreq,
      region: region
    )
  }

  func stepPrevious() {
    guard canStepPrevious else { return }
    period = period.previous(region: region)
  }

  func stepNext() {
    guard canStepNext else { return }
    period = period.next(region: region)
  }

  func syncPeriodToToday() {
    period = BudgetPeriod.containing(
      Date(),
      kind: kind,
      payAnchor: payAnchor,
      payFrequency: payFrequency,
      region: region
    )
  }

  func displayTitle() -> String {
    period.displayTitle(region: region)
  }

  var canStepPrevious: Bool {
    navigationOffset(fromTodayFor: period) > -maxNavigationOffset
  }

  var canStepNext: Bool {
    navigationOffset(fromTodayFor: period) < maxNavigationOffset
  }

  private func navigationOffset(fromTodayFor period: BudgetPeriod) -> Int {
    let todayPeriod = BudgetPeriod.containing(
      Date(),
      kind: kind,
      payAnchor: payAnchor,
      payFrequency: payFrequency,
      region: region
    )
    let offset = navigationOffset(from: todayPeriod, to: period)
    return offset
  }

  private func navigationOffset(from base: BudgetPeriod, to target: BudgetPeriod) -> Int {
    switch (base, target) {
    case let (.month(baseYM), .month(targetYM)):
      let yearDelta = targetYM.year - baseYM.year
      return yearDelta * 12 + (targetYM.month - baseYM.month)
    case let (.week(baseWeek), .week(targetWeek)):
      let c = region.calendar
      let baseStart = c.startOfDay(for: baseWeek.weekStart)
      let targetStart = c.startOfDay(for: targetWeek.weekStart)
      let days = c.dateComponents([.day], from: baseStart, to: targetStart).day ?? 0
      return days / 7
    case let (.payCycle(basePay), .payCycle(targetPay)):
      return targetPay.index - basePay.index
    default:
      return 0
    }
  }
}
