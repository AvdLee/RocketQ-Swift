import Foundation
import Testing

@testable import RocketQ

extension SharedInstanceTests {
	@Suite("Collecting emails and posting signals")
	struct Integration {
		@Test("An invalid API key turns the SDK into a no-op")
		func invalidAPIKeyBecomesNoOp() async {
			let harness = Harness(apiKey: "bad_key")

			harness.sdk.collect(email: "user@example.com")
			harness.sdk.signal("anything")

			await settle()
			#expect(harness.signups.isEmpty)
			#expect(harness.signals.isEmpty)
			#expect(harness.revenueCat.emails.isEmpty)
		}

		@Test("An unconfigured SDK ignores calls")
		func unconfiguredIsNoOp() async {
			let harness = Harness()
			harness.sdk.resetForTesting()

			harness.sdk.collect(email: "user@example.com")

			await settle()
			#expect(harness.signups.isEmpty)
		}

		@Test("collect stores the normalized email in RevenueCat and delivers the signup")
		func collectSetsRevenueCatEmailAndDelivers() async throws {
			let harness = Harness()

			harness.sdk.collect(email: "  USER@Example.com ", consentText: "Email me")

			#expect(await waitUntil { harness.signups.count == 1 })
			#expect(harness.revenueCat.emails == ["user@example.com"])

			let request = try #require(harness.signups.last)
			#expect(request.jsonBody?["email"] as? String == "user@example.com")
			#expect(request.jsonBody?["consent_text"] as? String == "Email me")
			#expect(request.jsonBody?["app_user_id"] as? String == "rc_user_123")
		}

		@Test("collect sends the trimmed source")
		func collectSendsTheSource() async throws {
			let harness = Harness()

			harness.sdk.collect(email: "user@example.com", source: " settings ")

			#expect(await waitUntil { harness.signups.count == 1 })
			#expect(harness.signups.last?.jsonBody?["source"] as? String == "settings")
		}

		@Test("A source that is not a short name is left out, and the signup is still delivered")
		func unusableSourceIsLeftOut() async throws {
			let harness = Harness()

			harness.sdk.collect(email: "user@example.com", source: "user@example.com")

			#expect(await waitUntil { harness.signups.count == 1 })
			let body = try #require(harness.signups.last?.jsonBody)
			#expect(body["source"] == nil)
		}

		@Test("Invalid emails are dropped before reaching RevenueCat or the network")
		func invalidEmailIsDropped() async {
			let harness = Harness()

			harness.sdk.collect(email: "not-an-email")

			await settle()
			#expect(harness.revenueCat.emails.isEmpty)
			#expect(harness.signups.isEmpty)
		}

		@Test("Rapid resubmits of the same email are deduplicated")
		func cooldownDedupesRapidResubmits() async {
			let harness = Harness()

			harness.sdk.collect(email: "user@example.com")
			harness.sdk.collect(email: "USER@example.com")

			#expect(await waitUntil { harness.signups.count == 1 })
			await settle()
			#expect(harness.revenueCat.emails == ["user@example.com"])
			#expect(harness.signups.count == 1)
		}

		@Test("The same email can be submitted again after the cooldown")
		func cooldownExpires() async {
			let harness = Harness()

			harness.sdk.collect(email: "user@example.com")
			#expect(await waitUntil { harness.signups.count == 1 })

			harness.clock.advance(ms: 31_000)
			harness.sdk.collect(email: "user@example.com")
			#expect(await waitUntil { harness.signups.count == 2 })
		}

		@Test("collect before RevenueCat is configured is skipped without consuming the cooldown")
		func collectBeforeRevenueCatIsConfigured() async {
			let revenueCat = FakeRevenueCat(appUserID: nil)
			let harness = Harness(revenueCat: revenueCat)

			harness.sdk.collect(email: "user@example.com")
			await settle()
			#expect(harness.revenueCat.emails.isEmpty)

			revenueCat.appUserID = "rc_1"
			harness.sdk.collect(email: "user@example.com")
			#expect(await waitUntil { harness.signups.count == 1 })
		}

		@Test("signal posts to the signals endpoint")
		func signalIsDelivered() async throws {
			let harness = Harness()

			harness.sdk.signal("  first_export ", properties: ["codec": "hevc"])

			#expect(await waitUntil { harness.signals.count == 1 })
			let body = try #require(harness.signals.last?.jsonBody)
			#expect(body["name"] as? String == "first_export")
			#expect(body["properties"] as? [String: String] == ["codec": "hevc"])
		}

		@Test("Empty signal names are dropped")
		func emptySignalNameIsDropped() async {
			let harness = Harness()

			harness.sdk.signal("   ")

			await settle()
			#expect(harness.signals.isEmpty)
		}
	}
}
