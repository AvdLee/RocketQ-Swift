import Foundation
import Testing

@testable import RocketQ

/// Parent suite for every test that touches the `RocketQ.shared` singleton.
///
/// The singleton is process-wide state, so these tests cannot run in parallel with each other. Everything else in the
/// test target is isolated and runs in parallel.
@Suite("RocketQ.shared", .serialized)
enum SharedInstanceTests {
  /// Resets the singleton and configures it with a stubbed backend.
  struct Harness {
    let sdk = RocketQ.shared
    let revenueCat: FakeRevenueCatBridge
    let signups = RequestRecorder()
    let signals = RequestRecorder()
    let clock = TestClock()

    init(
      apiKey: String = "rq_pub_test",
      isEnabled: Bool = true,
      revenueCat: FakeRevenueCatBridge = FakeRevenueCatBridge()
    ) {
      self.revenueCat = revenueCat
      sdk.resetForTesting()

      let signups = signups
      let signals = signals
      let endpoint = StubURLProtocol.register { request in
        if request.url?.path == "/v1/signals" {
          signals.record(request)
        } else {
          signups.record(request)
        }
        return .accepted
      }

      sdk.apply(
        Configuration(apiKey: apiKey, endpoint: endpoint, isEnabled: isEnabled),
        revenueCat: revenueCat,
        storageDirectory: makeTemporaryDirectory(),
        session: StubURLProtocol.makeSession(),
        sleep: { _ in },
        now: clock.now
      )
    }
  }
}
