import Foundation
import OSLog

struct Frequency: Codable, Hashable, Sendable {
  enum Unit: String, Codable, Sendable { case day, week, month, year }
  var unit: Unit
  var interval: Int

  init(unit: Unit, interval: Int) {
    if interval < 1 {
      AppLogger.validation.error(
        "Invalid Frequency interval \(interval, privacy: .public). Defaulting to 1."
      )
    }
    self.unit = unit
    self.interval = max(1, interval)
  }
}
