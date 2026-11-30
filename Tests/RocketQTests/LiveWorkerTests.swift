import Foundation
import Testing
@testable import RocketQ

/// Talks to a real RocketQ Worker (for example `wrangler dev`). Skipped unless `ROCKETQ_E2E_KEY` is set:
/// `ROCKETQ_E2E_KEY=rs_pub_… ROCKETQ_E2E_ENDPOINT=http://localhost:8799 ROCKETQ_E2E_EMAIL=you@example.com swift test --filter LiveWorkerTests`
@Suite(.serialized)
struct LiveWorkerTests {
  private static let environment = ProcessInfo.processInfo.environment

  @Test(.enabled(if: environment["ROCKETQ_E2E_KEY"] != nil))
  func collectReachesTheWorker() async throws {
    let sdk = RocketQ.shared
    sdk.resetForTesting()
    let fake = FakeRevenueCatBridge()
    sdk.apply(
      Configuration(
        apiKey: Self.environment["ROCKETQ_E2E_KEY"]!,
        endpoint: URL(string: Self.environment["ROCKETQ_E2E_ENDPOINT"] ?? "http://localhost:8799")!,
        logLevel: .debug
      ),
      revenueCat: fake,
      storageDirectory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString),
      session: nil,
      sleep: nil,
      now: nil
    )
    sdk.collect(email: Self.environment["ROCKETQ_E2E_EMAIL"] ?? "sdk-e2e@example.com", consentText: "Email me about my account and trial")
    try await Task.sleep(nanoseconds: 4_000_000_000)
    print("E2E bundle id: \(Bundle.main.bundleIdentifier ?? "nil"), app user id: \(fake.appUserID ?? "nil")")
  }
}
