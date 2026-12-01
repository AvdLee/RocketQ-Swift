import Foundation
import Testing

@testable import RocketQ

@Suite("SignupQueue")
struct SignupQueueTests {
  private let sleepRecorder = SleepRecorder()
  private let clock = TestClock()

  private func makeQueue(
    directory: URL = makeTemporaryDirectory(),
    revenueCat: FakeRevenueCatBridge = FakeRevenueCatBridge(),
    clock: TestClock? = nil,
    handler: @escaping StubURLProtocol.Handler
  ) -> SignupQueue {
    SignupQueue(
      storage: SignupQueueStorage(directoryURL: directory),
      apiClient: .forTesting(endpoint: StubURLProtocol.register(handler)),
      revenueCat: revenueCat,
      deviceIdentity: .forTesting(),
      logger: RocketQLogger(level: .none),
      sleep: sleepRecorder.sleep,
      now: (clock ?? self.clock).now
    )
  }

  @Test("An accepted signup leaves the queue")
  func acceptedSignupIsRemoved() async {
    let queue = makeQueue { _ in .accepted }
    await queue.enqueue(email: "user@example.com", consentText: nil)
    #expect(await waitUntil { await queue.pendingCount() == 0 })
  }

  @Test("A rejected signup leaves the queue because retrying cannot help")
  func clientErrorIsRemoved() async {
    let queue = makeQueue { _ in .clientError(message: "invalid email") }
    await queue.enqueue(email: "user@example.com", consentText: nil)
    #expect(await waitUntil { await queue.pendingCount() == 0 })
  }

  @Test("A rate-limited signup stays queued until the retry time")
  func rateLimitKeepsSignupAndSetsRetryTime() async throws {
    let queue = makeQueue { _ in .rateLimited(retryAfter: "30") }
    await queue.enqueue(email: "user@example.com", consentText: nil)

    #expect(await waitUntil { await queue.pendingSignups().first?.nextRetryAtMs != nil })
    let pending = await queue.pendingSignups()
    #expect(pending.count == 1)
    #expect(pending.first?.nextRetryAtMs == clock.nowMs() + 30_000)
    #expect(sleepRecorder.values.isEmpty)
  }

  @Test("A rate-limited signup is retried once its retry time has passed")
  func rateLimitedSignupIsRetriedAfterTheWait() async {
    let attempts = Counter()
    let queue = makeQueue { _ in
      attempts.increment()
      return attempts.value == 1 ? .rateLimited(retryAfter: "30") : .accepted
    }
    await queue.enqueue(email: "user@example.com", consentText: nil)
    #expect(await waitUntil { await queue.pendingSignups().first?.nextRetryAtMs != nil })

    await queue.flush()
    #expect(attempts.value == 1, "The retry time has not passed yet")

    clock.advance(ms: 31_000)
    await queue.flush()
    #expect(await queue.pendingCount() == 0)
  }

  @Test("Server errors are retried with exponential backoff, then parked")
  func serverErrorRetriesWithBackoff() async {
    let attempts = Counter()
    let queue = makeQueue { _ in
      attempts.increment()
      return .serverError
    }
    await queue.enqueue(email: "user@example.com", consentText: nil)

    #expect(await waitUntil { attempts.value == SignupQueue.maxSessionFailures })
    #expect(
      await waitUntil { await queue.pendingSignups().first?.sessionFailureCount == SignupQueue.maxSessionFailures })
    #expect(sleepRecorder.values == [1, 2, 4, 8, 16])
    #expect(await queue.pendingCount() == 1)
  }

  @Test("Backoff doubles and is capped", arguments: [(1, 1.0), (2, 2.0), (3, 4.0), (6, 32.0), (7, 60.0), (20, 60.0)])
  func backoffDelay(failures: Int, expected: TimeInterval) {
    #expect(SignupQueue.backoffDelay(afterFailures: failures) == expected)
  }

  @Test("Signups are skipped while RevenueCat has no App User ID")
  func signupsWaitForRevenueCat() async {
    let requests = Counter()
    let revenueCat = FakeRevenueCatBridge(isConfigured: false, appUserID: nil)
    let queue = makeQueue(revenueCat: revenueCat) { _ in
      requests.increment()
      return .accepted
    }

    await queue.enqueue(email: "user@example.com", consentText: nil)
    await queue.flush()
    #expect(requests.value == 0)
    #expect(await queue.pendingCount() == 1)

    revenueCat.appUserID = "rc_user_123"
    await queue.flush()
    #expect(await queue.pendingCount() == 0)
    #expect(requests.value == 1)
  }

  @Test("The oldest signups are dropped when the queue is full")
  func queueDropsOldestWhenFull() async {
    let queue = makeQueue { _ in .rateLimited(retryAfter: "3600") }
    let total = SignupQueue.maxQueued + 5

    for index in 0..<total {
      await queue.enqueue(email: "user\(index)@example.com", consentText: nil)
    }

    let pending = await queue.pendingSignups()
    #expect(pending.count == SignupQueue.maxQueued)
    #expect(pending.first?.email == "user5@example.com")
    #expect(pending.last?.email == "user\(total - 1)@example.com")
  }

  @Test("Pending signups survive a restart")
  func persistenceReloadsOnNewQueueInstance() async {
    let directory = makeTemporaryDirectory()
    let queueA = makeQueue(directory: directory) { _ in .rateLimited(retryAfter: "3600") }
    await queueA.enqueue(email: "persisted@example.com", consentText: "yes")
    #expect(await waitUntil { await queueA.pendingSignups().first?.nextRetryAtMs != nil })

    // The restarted queue runs one hour later, so the persisted retry time has passed.
    let laterClock = TestClock(startMs: clock.nowMs() + 3_601_000)
    let queueB = makeQueue(directory: directory, clock: laterClock) { _ in .accepted }
    let pending = await queueB.pendingSignups()
    #expect(pending.count == 1)
    #expect(pending.first?.email == "persisted@example.com")
    #expect(pending.first?.consentText == "yes")

    await queueB.flush()
    #expect(await queueB.pendingCount() == 0)
  }
}

extension StubResponse {
  fileprivate static func clientError(message: String) -> StubResponse {
    .clientError(status: 400, message: message)
  }
}
