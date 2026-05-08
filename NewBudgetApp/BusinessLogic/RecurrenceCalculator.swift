import Foundation
import SwiftDate

enum RecurrenceCalculator {
  private static let maxAdvanceSteps = 500_000

  static func occurrenceCount(
    anchor: Date,
    frequency: Frequency,
    windowStart: Date,
    windowEnd: Date,
    scheduleEnd: Date?,
    archivedAt: Date?,
    region: Region
  ) -> Int {
    var current = DateInRegion(anchor, region: region)
    let windowStartR = DateInRegion(windowStart, region: region)
    let windowEndR = DateInRegion(windowEnd, region: region)

    if current > windowEndR {
      return 0
    }

    var steps = 0
    while current < windowStartR {
      current = advance(current, frequency: frequency)
      steps += 1
      guard steps <= maxAdvanceSteps else {
        preconditionFailure("RecurrenceCalculator: exceeded max steps while seeking window start")
      }
      if current > windowEndR {
        return 0
      }
    }

    var count = 0
    while current <= windowEndR {
      let instant = current.date

      let passesArchive = archivedAt.map { instant < $0 } ?? true
      let passesScheduleEnd = scheduleEnd.map { instant <= $0 } ?? true
      if passesArchive && passesScheduleEnd {
        count += 1
      }

      current = advance(current, frequency: frequency)
      steps += 1
      guard steps <= maxAdvanceSteps else {
        preconditionFailure("RecurrenceCalculator: exceeded max steps while counting in window")
      }
    }

    return count
  }

  private static func advance(_ d: DateInRegion, frequency: Frequency) -> DateInRegion {
    switch frequency.unit {
    case .day:
      return d + [.day: frequency.interval]
    case .week:
      return d + [.day: 7 * frequency.interval]
    case .month:
      return d + [.month: frequency.interval]
    case .year:
      return d + [.year: frequency.interval]
    }
  }
}
