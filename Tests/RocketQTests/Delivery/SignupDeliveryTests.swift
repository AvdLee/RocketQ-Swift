import Foundation
import Testing

@testable import RocketQ

@Suite("SignupDelivery")
struct SignupDeliveryTests {
	private let recorder = RequestRecorder()

	private func makeDelivery(
		directory: URL = makeTemporaryDirectory(),
		revenueCat: FakeRevenueCat = FakeRevenueCat(),
		handler: @escaping StubURLProtocol.Handler
	) -> SignupDelivery {
		let recorder = recorder
		let endpoint = StubURLProtocol.register { request in
			recorder.record(request)
			return try handler(request)
		}
		return SignupDelivery(
			store: PendingSignupStore(directoryURL: directory),
			apiClient: .forTesting(endpoint: endpoint),
			revenueCat: revenueCat.link,
			deviceIdentity: .forTesting(),
			logger: RocketQLogger(level: .none)
		)
	}

	private func signup(_ email: String = "user@example.com") -> PendingSignup {
		PendingSignup(email: email, consentText: "ok", collectedAtMs: 1)
	}

	@Test("An accepted signup is delivered once and cleared")
	func acceptedSignupIsCleared() async {
		let delivery = makeDelivery { _ in .accepted }

		await delivery.submit(signup())

		#expect(recorder.count == 1)
		#expect(await delivery.pendingSignup == nil)
	}

	@Test("A rejected signup is cleared because retrying cannot help")
	func clientErrorIsCleared() async {
		let delivery = makeDelivery { _ in .clientError() }

		await delivery.submit(signup())

		#expect(recorder.count == 1)
		#expect(await delivery.pendingSignup == nil)
	}

	@Test("A failed delivery stays pending and is not retried by itself", arguments: [500, 429])
	func failedDeliveryStaysPending(status: Int) async {
		let delivery = makeDelivery { _ in StubResponse(status: status) }
		let signup = signup()

		await delivery.submit(signup)
		await settle()

		#expect(recorder.count == 1)
		#expect(await delivery.pendingSignup == signup)
	}

	@Test("A pending signup is delivered when delivery is triggered again")
	func pendingSignupIsRetriedOnTrigger() async {
		let attempts = Counter()
		let delivery = makeDelivery { _ in
			attempts.increment()
			return attempts.value == 1 ? .serverError : .accepted
		}

		await delivery.submit(signup())
		#expect(await delivery.pendingSignup != nil)

		await delivery.deliverPending()
		#expect(recorder.count == 2)
		#expect(await delivery.pendingSignup == nil)
	}

	@Test("A retry reuses the idempotency key")
	func retryReusesIdempotencyKey() async {
		let delivery = makeDelivery { _ in .serverError }
		let signup = signup()

		await delivery.submit(signup)
		await delivery.deliverPending()

		let keys = recorder.requests.map { $0.value(forHTTPHeaderField: "X-Idempotency-Key") }
		#expect(keys == [signup.id.uuidString.lowercased(), signup.id.uuidString.lowercased()])
	}

	@Test("A newer email replaces an undelivered one")
	func newerEmailReplacesOlder() async {
		let delivery = makeDelivery { _ in .serverError }
		let newer = signup("new@example.com")

		await delivery.submit(signup("old@example.com"))
		await delivery.submit(newer)

		#expect(await delivery.pendingSignup == newer)
		let emails = recorder.requests.compactMap { $0.jsonBody?["email"] as? String }
		#expect(emails == ["old@example.com", "new@example.com"])
	}

	@Test("Nothing is sent while RevenueCat has no App User ID")
	func waitsForRevenueCat() async {
		let revenueCat = FakeRevenueCat(appUserID: nil)
		let delivery = makeDelivery(revenueCat: revenueCat) { _ in .accepted }

		await delivery.submit(signup())
		#expect(recorder.isEmpty)
		#expect(await delivery.pendingSignup != nil)

		revenueCat.appUserID = "rc_user_123"
		await delivery.deliverPending()
		#expect(recorder.count == 1)
		#expect(await delivery.pendingSignup == nil)
	}

	@Test("An undelivered signup survives a restart")
	func pendingSignupSurvivesRestart() async {
		let directory = makeTemporaryDirectory()
		let signup = signup("persisted@example.com")
		await makeDelivery(directory: directory) { _ in .serverError }.submit(signup)

		let restarted = makeDelivery(directory: directory) { _ in .accepted }
		#expect(await restarted.pendingSignup == signup)

		await restarted.deliverPending()
		#expect(await restarted.pendingSignup == nil)
		#expect(PendingSignupStore(directoryURL: directory).load() == nil)
	}
}
