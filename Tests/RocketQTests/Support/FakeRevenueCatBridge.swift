import Foundation

@testable import RocketQ

/// A RevenueCat stand-in that records the emails it was asked to store.
final class FakeRevenueCatBridge: RevenueCatBridge, Sendable {
  private struct State {
    var isConfigured: Bool
    var appUserID: String?
    var emails: [String] = []
  }

  private let state: Locked<State>

  init(isConfigured: Bool = true, appUserID: String? = "rc_user_123") {
    state = Locked(State(isConfigured: isConfigured, appUserID: appUserID))
  }

  var isConfigured: Bool {
    get { state.withLock { $0.isConfigured } }
    set { state.withLock { $0.isConfigured = newValue } }
  }

  var appUserID: String? {
    get { state.withLock { $0.appUserID } }
    set { state.withLock { $0.appUserID = newValue } }
  }

  var emails: [String] { state.withLock { $0.emails } }

  func setEmail(_ email: String) {
    state.withLock { $0.emails.append(email) }
  }
}
