import Foundation
import Testing

@testable import RocketQ

@Suite("PendingSignupStore")
struct PendingSignupStoreTests {
	@Test("A saved signup round-trips")
	func roundTrip() {
		let store = PendingSignupStore(directoryURL: makeTemporaryDirectory())
		let signup = PendingSignup(email: "a@example.com", consentText: "yes", collectedAtMs: 1)

		store.save(signup)

		#expect(store.load() == signup)
	}

	@Test("Saving replaces the previous signup")
	func saveReplaces() {
		let store = PendingSignupStore(directoryURL: makeTemporaryDirectory())
		let newer = PendingSignup(email: "b@example.com", consentText: nil, collectedAtMs: 2)

		store.save(PendingSignup(email: "a@example.com", consentText: nil, collectedAtMs: 1))
		store.save(newer)

		#expect(store.load() == newer)
	}

	@Test("Clearing removes the signup")
	func clear() {
		let store = PendingSignupStore(directoryURL: makeTemporaryDirectory())
		store.save(PendingSignup(email: "a@example.com", consentText: nil, collectedAtMs: 1))

		store.clear()

		#expect(store.load() == nil)
	}

	@Test("A missing file loads as nothing")
	func missingFile() {
		#expect(PendingSignupStore(directoryURL: makeTemporaryDirectory()).load() == nil)
	}

	@Test("A corrupt file loads as nothing instead of crashing")
	func corruptFile() throws {
		let directory = makeTemporaryDirectory()
		let store = PendingSignupStore(directoryURL: directory)
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		try Data("not json".utf8).write(to: store.fileURL)

		#expect(store.load() == nil)
	}
}
