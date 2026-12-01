import Foundation
import Testing

@testable import RocketQ

extension SharedInstanceTests {
  /// Talks to a real RocketQ backend (for example a local worker started with `wrangler dev`).
  ///
  /// Skipped unless `ROCKETQ_E2E_KEY` is set:
  ///
  /// ```sh
  /// ROCKETQ_E2E_KEY=rq_pub_… ROCKETQ_E2E_ENDPOINT=http://localhost:8799 ROCKETQ_E2E_EMAIL=you@example.com \
  ///   swift test --filter LiveWorkerTests
  /// ```
  @Suite("Live RocketQ backend")
  struct LiveWorkerTests {
    private static let environment = ProcessInfo.processInfo.environment

    @Test(.enabled(if: environment["ROCKETQ_E2E_KEY"] != nil))
    func collectReachesTheBackend() async throws {
      let apiKey = try #require(Self.environment["ROCKETQ_E2E_KEY"])
      let endpoint = try #require(URL(string: Self.environment["ROCKETQ_E2E_ENDPOINT"] ?? "http://localhost:8799"))
      let email = Self.environment["ROCKETQ_E2E_EMAIL"] ?? "sdk-e2e@example.com"

      let sdk = RocketQ.shared
      sdk.resetForTesting()
      sdk.apply(
        Configuration(apiKey: apiKey, endpoint: endpoint, logLevel: .debug),
        revenueCat: FakeRevenueCatBridge(),
        storageDirectory: makeTemporaryDirectory()
      )

      sdk.collect(email: email, consentText: "Email me about my account and trial")

      // The pending queue is private to the SDK, so give the real network round trip time to complete.
      try await Task.sleep(nanoseconds: 4_000_000_000)
    }
  }
}
