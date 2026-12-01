import Foundation

/// Connects RocketQ to your RevenueCat setup without linking RevenueCat itself.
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
  /// The current RevenueCat App User ID, or `nil` while `Purchases` is not configured yet.
  public var appUserID: @Sendable () -> String?

  /// Stores the email on the RevenueCat customer.
  public var setEmail: @Sendable (String) -> Void

  /// Creates a link from two closures that read from and write to your RevenueCat instance.
  ///
  /// - Parameters:
  ///   - appUserID: Returns the RevenueCat App User ID, or `nil` while RevenueCat is not configured.
  ///   - setEmail: Stores the given email address on the RevenueCat customer.
  public init(
    appUserID: @escaping @Sendable () -> String?,
    setEmail: @escaping @Sendable (String) -> Void
  ) {
    self.appUserID = appUserID
    self.setEmail = setEmail
  }
}
