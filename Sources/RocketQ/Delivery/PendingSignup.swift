import Foundation

/// An email signup that has not been accepted by RocketQ yet. Persisted to disk until it is delivered.
struct PendingSignup: Codable, Sendable, Equatable, Identifiable {
	/// Doubles as the idempotency key, so a retried delivery never creates a second signup.
	let id: UUID

	/// The normalized email address.
	let email: String

	/// The consent copy the customer agreed to, if the host app provided one.
	let consentText: String?

	/// When the email was collected, in milliseconds since the Unix epoch.
	let collectedAtMs: Int

	/// Where in the host app the email was collected, for example `onboarding`.
	let source: String?

	/// The host app's version at the moment of collection, so a retry after an update still reports the right one.
	let appVersion: String?

	/// Creates a signup. A new random `id` is generated unless one is provided.
	init(
		id: UUID = UUID(),
		email: String,
		consentText: String?,
		collectedAtMs: Int,
		source: String? = nil,
		appVersion: String? = nil
	) {
		self.id = id
		self.email = email
		self.consentText = consentText
		self.collectedAtMs = collectedAtMs
		self.source = source
		self.appVersion = appVersion
	}
}
