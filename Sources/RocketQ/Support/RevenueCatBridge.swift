import Foundation

/// The internal abstraction over RevenueCat, so the queues and tests never depend on the host app's closures.
protocol RevenueCatBridge: Sendable {
  /// Whether RevenueCat is configured and can currently provide an App User ID.
  var isConfigured: Bool { get }
  /// The current RevenueCat App User ID, or `nil` while RevenueCat is not configured.
  var appUserID: String? { get }
  /// Stores `email` on the current RevenueCat customer.
  func setEmail(_ email: String)
}

/// The production bridge, backed by the closures of a ``RevenueCatLink``.
struct ClosureRevenueCatBridge: RevenueCatBridge {
  let link: RevenueCatLink

  var isConfigured: Bool { link.appUserID() != nil }
  var appUserID: String? { link.appUserID() }

  func setEmail(_ email: String) {
    guard isConfigured else { return }
    link.setEmail(email)
  }
}
