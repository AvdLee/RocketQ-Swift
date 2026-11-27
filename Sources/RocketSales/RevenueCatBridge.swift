import Foundation
import RevenueCat

protocol RevenueCatBridge: Sendable {
  var isConfigured: Bool { get }
  var appUserID: String? { get }
  func setEmail(_ email: String)
}

struct LiveRevenueCatBridge: RevenueCatBridge {
  var isConfigured: Bool { Purchases.isConfigured }

  var appUserID: String? {
    guard isConfigured else { return nil }
    return Purchases.shared.appUserID
  }

  func setEmail(_ email: String) {
    guard isConfigured else { return }
    Purchases.shared.attribution.setEmail(email)
  }
}