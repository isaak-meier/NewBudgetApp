import Foundation
import OSLog

enum AppLogger {
  private static let subsystem = Bundle.main.bundleIdentifier ?? "NewBudgetApp"

  static let validation = Logger(subsystem: subsystem, category: "validation")
}
