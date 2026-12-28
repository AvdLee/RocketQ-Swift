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

	@Test("The source and app version survive a restart")
	func keepsSourceAndAppVersion() {
		let store = PendingSignupStore(directoryURL: makeTemporaryDirectory())
		let signup = PendingSignup(
			email: "a@example.com", consentText: nil, collectedAtMs: 1, source: "paywall", appVersion: "2.3.1")

		store.save(signup)

		#expect(store.load() == signup)
	}

	@Test("A signup saved by an earlier SDK version still loads")
	func loadsEarlierFormat() throws {
		let directory = makeTemporaryDirectory()
		let store = PendingSignupStore(directoryURL: directory)
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		let json = #"{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","email":"a@example.com","collectedAtMs":1}"#
		try Data(json.utf8).write(to: store.fileURL)

		let loaded = try #require(store.load())

		#expect(loaded.email == "a@example.com")
		#expect(loaded.source == nil)
		#expect(loaded.appVersion == nil)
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
