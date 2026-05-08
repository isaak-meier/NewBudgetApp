import Observation
import SwiftUI

/// Global "Colors Mode" state and per-element palette rotation.
@Observable
@MainActor
final class ColorModeController {
  static let palette: [String] = [
    "#EF476F",
    "#FFD166",
    "#06D6A0",
    "#118AB2",
    "#073B4C"
  ]

  private enum Keys {
    static let enabled = "colorMode.enabled"
  }

  private let defaults: UserDefaults
  private var elementIndices: [String: Int] = [:]

  var isEnabled: Bool {
    didSet {
      defaults.set(isEnabled, forKey: Keys.enabled)
    }
  }

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    self.isEnabled = defaults.bool(forKey: Keys.enabled)
  }

  func cycleColor(for elementID: String) -> String {
    let nextIndex = ((elementIndices[elementID] ?? -1) + 1) % Self.palette.count
    elementIndices[elementID] = nextIndex
    return Self.palette[nextIndex]
  }

  func setColor(_ hex: String, for elementID: String) {
    guard let idx = Self.palette.firstIndex(of: hex) else { return }
    elementIndices[elementID] = idx
  }

  func colorHex(for elementID: String) -> String? {
    guard let idx = elementIndices[elementID], Self.palette.indices.contains(idx) else {
      return nil
    }
    return Self.palette[idx]
  }
}

