import Foundation

enum HomeScrollHintPolicy {
  static let delay: Double = 5
  static func shouldShow(idleSeconds: Double, remaining: Double, isActive: Bool) -> Bool {
    isActive && idleSeconds >= delay && remaining > 80
  }
}
