import Foundation

enum CurrencyFormatting {
  static func format(_ decimal: Decimal) -> String {
    let code = Locale.current.currency?.identifier ?? "USD"
    return decimal.formatted(.currency(code: code))
  }
}
