import Foundation

enum RolloverUserDefaults {
  private static let key = "budget.lastCompletedRolloverYearMonth"

  /// Last calendar month for which global rollover credits were fully applied (persisted as `yyyy-MM`).
  static func load(calendar: Calendar) -> YearMonth? {
    _ = calendar // reserved for future locale-specific parsing
    guard let raw = UserDefaults.standard.string(forKey: key) else { return nil }
    let parts = raw.split(separator: "-", omittingEmptySubsequences: false)
    guard parts.count == 2,
      let y = Int(parts[0]),
      let m = Int(parts[1])
    else {
      return nil
    }
    return YearMonth(year: y, month: m)
  }

  static func saveLastCompleted(_ ym: YearMonth) {
    let raw = String(format: "%04d-%02d", ym.year, ym.month)
    UserDefaults.standard.set(raw, forKey: key)
  }

  /// Call when wiping the store (e.g. Settings → delete all).
  static func clearLastCompleted() {
    UserDefaults.standard.removeObject(forKey: key)
  }
}
