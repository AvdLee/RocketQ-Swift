import Foundation
import Testing

@testable import RocketQ

@Suite("SignalDelivery")
struct SignalDeliveryTests {
	private let recorder = RequestRecorder()
	private let sleepRecorder = SleepRecorder()

	private func makeDelivery(
		revenueCat: FakeRevenueCat = FakeRevenueCat(),
		handler: @escaping StubURLProtocol.Handler
	) -> SignalDelivery {
		let recorder = recorder
		let endpoint = StubURLProtocol.register { request in
			recorder.record(request)
			return try handler(request)
		}
		return SignalDelivery(
			apiClient: .forTesting(endpoint: endpoint),
			revenueCat: revenueCat.link,
			deviceIdentity: .forTesting(),
			logger: RocketQLogger(level: .none),
			sleep: sleepRecorder.sleep
		)
	}

	private func signal(_ name: String = "first_export") -> OutgoingSignal {
		OutgoingSignal(name: name, properties: ["codec": "hevc"], occurredAtMs: 1)
	}

	@Test("An accepted signal is sent once")
	func acceptedSignalIsSentOnce() async throws {
		let delivery = makeDelivery { _ in .accepted }

		await delivery.send(signal())

		#expect(recorder.count == 1)
		let request = try #require(recorder.last)
		#expect(request.url?.path == "/v1/signals")
		#expect(request.jsonBody?["name"] as? String == "first_export")
		#expect(sleepRecorder.values.isEmpty)
	}

	@Test("A rejected signal is dropped without retrying")
	func clientErrorIsNotRetried() async {
		let delivery = makeDelivery { _ in .clientError() }

		await delivery.send(signal())

		#expect(recorder.count == 1)
	}

	@Test("Transport failures are retried with a growing delay, then dropped")
	func transportFailuresAreRetriedThenDropped() async {
		let delivery = makeDelivery { _ in .serverError }

		await delivery.send(signal())

		#expect(recorder.count == SignalDelivery.maxAttempts)
		#expect(sleepRecorder.values == [2, 4])
	}

	@Test("A signal that fails once is delivered on the retry")
	func signalRecoversOnRetry() async {
		let attempts = Counter()
		let delivery = makeDelivery { _ in
			attempts.increment()
			return attempts.value == 1 ? .serverError : .accepted
		}

		await delivery.send(signal())

		#expect(recorder.count == 2)
		#expect(sleepRecorder.values == [2])
	}

	@Test("A retry reuses the idempotency key")
	func retryReusesIdempotencyKey() async {
		let delivery = makeDelivery { _ in .serverError }
		let signal = signal()

		await delivery.send(signal)

		let keys = Set(recorder.requests.map { $0.value(forHTTPHeaderField: "X-Idempotency-Key") })
		#expect(keys == [signal.id.uuidString.lowercased()])
	}

	@Test("Rate limiting waits for Retry-After, capped", arguments: [("12", 12.0), ("3600", 30.0)])
	func rateLimitWait(retryAfter: String, expectedWait: TimeInterval) async {
		let attempts = Counter()
		let delivery = makeDelivery { _ in
			attempts.increment()
			return attempts.value == 1 ? .rateLimited(retryAfter: retryAfter) : .accepted
		}

		await delivery.send(signal())

		#expect(sleepRecorder.values == [expectedWait])
		#expect(recorder.count == 2)
	}

	@Test("Signals are dropped while RevenueCat has no App User ID")
	func droppedWithoutRevenueCat() async {
		let delivery = makeDelivery(revenueCat: FakeRevenueCat(appUserID: nil)) { _ in
			.accepted
		}

		await delivery.send(signal())

		#expect(recorder.isEmpty)
	}
}
