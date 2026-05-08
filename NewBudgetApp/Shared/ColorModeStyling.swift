import SwiftUI

struct ColorModeRowModifier: ViewModifier {
  @Environment(ColorModeController.self) private var colorMode
  let elementID: String
  let fallbackHex: String?

  func body(content: Content) -> some View {
    content
      .listRowBackground(rowBackground)
      .contentShape(Rectangle())
      .simultaneousGesture(
        TapGesture().onEnded {
          guard colorMode.isEnabled else { return }
          _ = colorMode.cycleColor(for: elementID)
        }
      )
  }

  private var rowBackground: some View {
    Group {
      if let activeHex = colorMode.colorHex(for: elementID) {
        Color(hex: activeHex).opacity(0.2)
      } else if let fallbackHex {
        Color(hex: fallbackHex).opacity(0.18)
      } else {
        Color.clear
      }
    }
  }
}

extension View {
  func colorModeRow(_ elementID: String, fallbackHex: String? = nil) -> some View {
    modifier(ColorModeRowModifier(elementID: elementID, fallbackHex: fallbackHex))
  }
}

extension Color {
  init(hex: String) {
    let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
    var int: UInt64 = 0
    Scanner(string: cleaned).scanHexInt64(&int)
    let a, r, g, b: UInt64
    switch cleaned.count {
    case 3:
      (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
    case 6:
      (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
    case 8:
      (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
    default:
      (a, r, g, b) = (255, 0, 122, 1)
    }
    self.init(
      .sRGB,
      red: Double(r) / 255,
      green: Double(g) / 255,
      blue: Double(b) / 255,
      opacity: Double(a) / 255
    )
  }
}

