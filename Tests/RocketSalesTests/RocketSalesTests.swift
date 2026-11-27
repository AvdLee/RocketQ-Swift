import Foundation
import Testing
@testable import RocketSales

@Suite(.serialized)
struct RocketSalesIntegrationTests {
  @Test func invalidAPIKeyBecomesNoOp() async {
    let sdk = RocketSales.shared
    sdk.resetForTesting()

    sdk.apply(
      Configuration(apiKey: "bad_key"),
      revenueCat: FakeRevenueCatBridge(),
      storageDirectory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString),
      session: TestURLSessionFactory.make(),
      sleep: { _ in }
    )

    let calls = CounterBox()
    StubURLProtocol.requestHandler = { _ in
      calls.increment()
      return (HTTPURLResponse(url: URL(string: "https://example.test")!, statusCode: 202, httpVersion: nil, headerFields: nil)!, Data())
    }

    sdk.collect(email: "user@example.com", consentText: nil)
    try? await Task.sleep(nanoseconds: 100_000_000)
    #expect(calls.value == 0)
  }

  @Test func cooldownDedupesRapidResubmits() async throws {
    let sdk = RocketSales.shared
    sdk.resetForTesting()
    let clock = TestClock()
    let fake = FakeRevenueCatBridge()
    let networkCalls = CounterBox()

    StubURLProtocol.requestHandler = { _ in
      networkCalls.increment()
      return (HTTPURLResponse(url: URL(string: "https://sales.example.test/v1/signups")!, statusCode: 202, httpVersion: nil, headerFields: nil)!, Data())
    }

    sdk.apply(
      Configuration(apiKey: "rs_pub_test", endpoint: URL(string: "https://sales.example.test")!),
      revenueCat: fake,
      storageDirectory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString),
      session: TestURLSessionFactory.make(),
      sleep: { _ in },
      now: { clock.nowMs() }
    )

    sdk.collect(email: "user@example.com", consentText: nil)
    sdk.collect(email: "user@example.com", consentText: nil)

    try await Task.sleep(nanoseconds: 300_000_000)
    #expect(fake.emails == ["user@example.com"])
    #expect(networkCalls.value == 1)
  }

  @Test func collectSetsRevenueCatEmailAndEnqueuesSignup() async throws {
    let sdk = RocketSales.shared
    sdk.resetForTesting()
    let fake = FakeRevenueCatBridge()
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    let capturedBodies = CounterBox()
    StubURLProtocol.requestHandler = { _ in
      capturedBodies.increment()
      return (HTTPURLResponse(url: URL(string: "https://sales.example.test/v1/signups")!, statusCode: 202, httpVersion: nil, headerFields: nil)!, Data())
    }

    sdk.apply(
      Configuration(apiKey: "rs_pub_test", endpoint: URL(string: "https://sales.example.test")!),
      revenueCat: fake,
      storageDirectory: dir,
      session: TestURLSessionFactory.make(),
      sleep: { _ in }
    )

    sdk.collect(email: "  USER@Example.com ", consentText: "Email me")
    try await Task.sleep(nanoseconds: 300_000_000)

    #expect(fake.emails == ["user@example.com"])

    let storage = SignupQueueStorage(directoryURL: dir)
    let pending = storage.load()
    #expect(pending.isEmpty)
    #expect(capturedBodies.value == 1)
  }
}
