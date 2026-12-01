import Foundation
import Testing

@testable import RocketQ

@Suite("SignalQueue")
struct SignalQueueTests {
  private let recorder = RequestRecorder()
  private let sleepRecorder = SleepRecorder()

  private func makeQueue(
    revenueCat: FakeRevenueCatBridge = FakeRevenueCatBridge(appUserID: "rc_1"),
    response: StubResponse = .accepted
  ) -> SignalQueue {
    let recorder = recorder
    let endpoint = StubURLProtocol.register { request in
      recorder.record(request)
      return response
    }
    return SignalQueue(
      apiClient: .forTesting(endpoint: endpoint),
      revenueCat: revenueCat,
      deviceIdentity: .forTesting(),
      logger: RocketQLogger(level: .none),
      sleep: sleepRecorder.sleep
    )
  }

  @Test("Signals are delivered in order and leave the queue")
  func signalsAreDeliveredInOrder() async {
    let queue = makeQueue()

    await queue.enqueue(name: "first", properties: nil)
    await queue.enqueue(name: "second", properties: ["key": "value"])
    #expect(await waitUntil { await queue.pendingCount() == 0 })

    let names = recorder.requests.compactMap { $0.jsonBody?["name"] as? String }
    #expect(names == ["first", "second"])
  }

  @Test("A rejected signal is dropped")
  func clientErrorDropsSignal() async {
    let queue = makeQueue(response: .clientError())
    await queue.enqueue(name: "bad", properties: nil)
    #expect(await waitUntil { await queue.pendingCount() == 0 })
  }

  @Test("Transport failures keep the signal for the next flush")
  func serverErrorKeepsSignal() async {
    let queue = makeQueue(response: .serverError)
    await queue.enqueue(name: "later", properties: nil)
    #expect(await waitUntil { recorder.count >= 1 })
    await settle()
    #expect(await queue.pendingCount() == 1)
  }

  @Test("Rate limiting waits for the server-provided delay")
  func rateLimitWaitsForRetryAfter() async {
    let queue = makeQueue(response: .rateLimited(retryAfter: "12"))
    await queue.enqueue(name: "slow_down", properties: nil)
    #expect(await waitUntil { sleepRecorder.values == [12] })
    #expect(await queue.pendingCount() == 1)
  }

  @Test("Nothing is sent while RevenueCat has no App User ID")
  func signalsWaitForRevenueCat() async {
    let revenueCat = FakeRevenueCatBridge(isConfigured: false, appUserID: nil)
    let queue = makeQueue(revenueCat: revenueCat)

    await queue.enqueue(name: "early", properties: nil)
    await settle()
    #expect(recorder.isEmpty)

    revenueCat.isConfigured = true
    revenueCat.appUserID = "rc_1"
    await queue.flush()
    #expect(recorder.count == 1)
    #expect(await queue.pendingCount() == 0)
  }

  @Test("The oldest signals are dropped when the queue is full")
  func queueDropsOldestWhenFull() async {
    let queue = makeQueue(revenueCat: FakeRevenueCatBridge(isConfigured: false, appUserID: nil))
    for index in 0..<(SignalQueue.maxQueued + 5) {
      await queue.enqueue(name: "signal_\(index)", properties: nil)
    }
    #expect(await queue.pendingCount() == SignalQueue.maxQueued)
  }
}
