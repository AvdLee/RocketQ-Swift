import Testing

@testable import RocketQ

@Suite("ClosureRevenueCatBridge")
struct RevenueCatBridgeTests {
  private final class Box: Sendable {
    private let state = Locked<(appUserID: String?, emails: [String])>((nil, []))

    var appUserID: String? {
      get { state.withLock { $0.appUserID } }
      set { state.withLock { $0.appUserID = newValue } }
    }

    var emails: [String] { state.withLock { $0.emails } }

    func add(_ email: String) {
      state.withLock { $0.emails.append(email) }
    }
  }

  private func makeBridge(box: Box) -> ClosureRevenueCatBridge {
    ClosureRevenueCatBridge(
      link: RevenueCatLink(appUserID: { box.appUserID }, setEmail: { box.add($0) })
    )
  }

  @Test("The bridge is unconfigured until an App User ID exists")
  func configurationFollowsAppUserID() {
    let box = Box()
    let bridge = makeBridge(box: box)
    #expect(!bridge.isConfigured)
    #expect(bridge.appUserID == nil)

    box.appUserID = "rc_1"
    #expect(bridge.isConfigured)
    #expect(bridge.appUserID == "rc_1")
  }

  @Test("Emails are only forwarded once RevenueCat is configured")
  func setEmailRequiresConfiguration() {
    let box = Box()
    let bridge = makeBridge(box: box)

    bridge.setEmail("early@example.com")
    #expect(box.emails.isEmpty)

    box.appUserID = "rc_1"
    bridge.setEmail("user@example.com")
    #expect(box.emails == ["user@example.com"])
  }
}
