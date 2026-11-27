import Foundation
import Testing
@testable import RocketSales

/// Talks to a real RocketSales Worker (for example `wrangler dev`). Skipped unless `ROCKETSALES_E2E_KEY` is set:
/// `ROCKETSALES_E2E_KEY=rs_pub_… ROCKETSALES_E2E_ENDPOINT=http://localhost:8799 ROCKETSALES_E2E_EMAIL=you@example.com swift test --filter LiveWorkerTests`
@Suite(.serialized)
struct LiveWorkerTests {
  private static let environment = ProcessInfo.processInfo.environment

  @Test(.enabled(if: environment["ROCKETSALES_E2E_KEY"] != nil))
  func collectReachesTheWorker() async throws {
    let sdk = RocketSales.shared
    sdk.resetForTesting()
    let fake = FakeRevenueCatBridge()
    sdk.apply(
      Configuration(
        apiKey: Self.environment["ROCKETSALES_E2E_KEY"]!,
        endpoint: URL(string: Self.environment["ROCKETSALES_E2E_ENDPOINT"] ?? "http://localhost:8799")!,
        logLevel: .debug
      ),
      revenueCat: fake,
      storageDirectory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString),
      session: nil,
      sleep: nil,
      now: nil
    )
    sdk.collect(email: Self.environment["ROCKETSALES_E2E_EMAIL"] ?? "sdk-e2e@example.com", consentText: "Email me about my account and trial")
    try await Task.sleep(nanoseconds: 4_000_000_000)
    print("E2E bundle id: \(Bundle.main.bundleIdentifier ?? "nil"), app user id: \(fake.appUserID ?? "nil")")
  }
}
