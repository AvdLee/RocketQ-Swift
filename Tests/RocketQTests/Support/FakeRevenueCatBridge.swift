import Foundation
@testable import RocketQ

final class FakeRevenueCatBridge: RevenueCatBridge, @unchecked Sendable {
  var isConfigured: Bool
  var appUserID: String?
  private(set) var emails: [String] = []

  init(isConfigured: Bool = true, appUserID: String? = "rc_user_123") {
    self.isConfigured = isConfigured
    self.appUserID = appUserID
  }

  func setEmail(_ email: String) {
    emails.append(email)
  }
}