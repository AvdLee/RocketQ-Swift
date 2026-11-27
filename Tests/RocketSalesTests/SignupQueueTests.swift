import Foundation
import Testing
@testable import RocketSales

@Suite(.serialized)
struct SignupQueueTests {
  private func makeQueue(
    handler: @escaping @Sendable (URLRequest) throws -> (HTTPURLResponse, Data),
    sleep: @escaping SleepFunction = { _ in },
    now: @escaping @Sendable () -> Int = { 1_000 },
    directory: URL? = nil
  ) -> SignupQueue {
    StubURLProtocol.requestHandler = handler
    let dir = directory ?? FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let logger = Logger(level: .none)
    let client = APIClient(
      apiKey: "rs_pub_test",
      endpoint: URL(string: "https://sales.example.test")!,
      logger: logger,
      session: TestURLSessionFactory.make()
    )
    let queue = SignupQueue(
      storage: SignupQueueStorage(directoryURL: dir),
      apiClient: client,
      revenueCat: FakeRevenueCatBridge(),
      deviceIdentity: DeviceIdentity(),
      logger: logger,
      sleep: sleep,
      now: now
    )
    return queue
  }

  @Test func acceptedResponseRemovesFromQueue() async {
    let queue = makeQueue { request in
      _ = request
      return (HTTPURLResponse(url: URL(string: "https://sales.example.test/v1/signups")!, statusCode: 202, httpVersion: nil, headerFields: nil)!, Data())
    }
    await queue.enqueue(email: "user@example.com", consentText: nil)
    #expect(await queue.pendingCount() == 1)
    await queue.flush()
    #expect(await queue.pendingCount() == 0)
  }

  @Test func clientErrorDropsFromQueue() async {
    let queue = makeQueue { _ in
      let body = #"{"error":"invalid email"}"#.data(using: .utf8)!
      return (HTTPURLResponse(url: URL(string: "https://sales.example.test/v1/signups")!, statusCode: 400, httpVersion: nil, headerFields: nil)!, body)
    }
    await queue.enqueue(email: "user@example.com", consentText: nil)
    await queue.flush()
    #expect(await queue.pendingCount() == 0)
  }

  @Test func rateLimitKeepsEntryAndSetsRetryAfter() async throws {
    let clock = TestClock()
    let sleepRecorder = SleepRecorder()
    let queue = makeQueue(
      handler: { _ in
        let body = Data()
        let response = HTTPURLResponse(
          url: URL(string: "https://sales.example.test/v1/signups")!,
          statusCode: 429,
          httpVersion: nil,
          headerFields: ["Retry-After": "30"]
        )!
        return (response, body)
      },
      sleep: { duration in
        sleepRecorder.record(duration)
      },
      now: { clock.nowMs() }
    )

    await queue.enqueue(email: "user@example.com", consentText: nil)
    await queue.flush()
    #expect(await queue.pendingCount() == 1)
    let pending = await queue.pendingSignups()
    #expect(pending.first?.nextRetryAtMs == clock.nowMs() + 30_000)
    #expect(sleepRecorder.values.isEmpty)
  }

  @Test func serverErrorRetriesWithBackoff() async {
    let attempts = CounterBox()
    let sleepRecorder = SleepRecorder()
    let queue = makeQueue(
      handler: { _ in
        attempts.increment()
        return (
          HTTPURLResponse(url: URL(string: "https://sales.example.test/v1/signups")!, statusCode: 500, httpVersion: nil, headerFields: nil)!,
          Data()
        )
      },
      sleep: { duration in
        sleepRecorder.record(duration)
      }
    )

    await queue.enqueue(email: "user@example.com", consentText: nil)
    await queue.flush()

    #expect(attempts.value >= 6)
    #expect(Array(sleepRecorder.values.prefix(3)) == [1, 2, 4])
    #expect(await queue.pendingCount() == 1)
  }

  @Test func persistenceReloadsOnNewQueueInstance() async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let handler: @Sendable (URLRequest) throws -> (HTTPURLResponse, Data) = { _ in
      (HTTPURLResponse(url: URL(string: "https://sales.example.test/v1/signups")!, statusCode: 202, httpVersion: nil, headerFields: nil)!, Data())
    }

    let queueA = makeQueue(handler: handler, directory: directory)
    await queueA.enqueue(email: "persisted@example.com", consentText: "yes")

    let queueB = makeQueue(handler: handler, directory: directory)
    let pending = await queueB.pendingSignups()
    #expect(pending.count == 1)
    #expect(pending.first?.email == "persisted@example.com")

    await queueB.flush()
    #expect(await queueB.pendingCount() == 0)
  }
}