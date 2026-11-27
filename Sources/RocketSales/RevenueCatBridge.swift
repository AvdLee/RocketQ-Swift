import Foundation

/// Connects RocketSales to your RevenueCat setup without linking RevenueCat itself.
///
/// A package that depends on `purchases-ios` cannot be used in an app that uses `purchases-ios-spm`
/// (SwiftPM rejects the duplicate targets), so the SDK takes two closures instead of importing RevenueCat.
///
/// ```swift
/// RevenueCatLink(
///   appUserID: { Purchases.isConfigured ? Purchases.shared.appUserID : nil },
///   setEmail: { Purchases.shared.attribution.setEmail($0) }
/// )
/// ```
public struct RevenueCatLink: Sendable {
  /// The current RevenueCat App User ID, or nil while `Purchases` is not configured yet.
  public var appUserID: @Sendable () -> String?
  /// Stores the email on the RevenueCat customer.
  public var setEmail: @Sendable (String) -> Void

  public init(
    appUserID: @escaping @Sendable () -> String?,
    setEmail: @escaping @Sendable (String) -> Void
  ) {
    self.appUserID = appUserID
    self.setEmail = setEmail
  }
}

protocol RevenueCatBridge: Sendable {
  var isConfigured: Bool { get }
  var appUserID: String? { get }
  func setEmail(_ email: String)
}

struct ClosureRevenueCatBridge: RevenueCatBridge {
  let link: RevenueCatLink

  var isConfigured: Bool { link.appUserID() != nil }
  var appUserID: String? { link.appUserID() }

  func setEmail(_ email: String) {
    guard isConfigured else { return }
    link.setEmail(email)
  }
}

/// Used before `configure` runs: RevenueCat is never reachable.
struct UnconfiguredRevenueCatBridge: RevenueCatBridge {
  var isConfigured: Bool { false }
  var appUserID: String? { nil }
  func setEmail(_ email: String) {}
}
