import Foundation

/// A signup that is waiting to be delivered to RocketQ. Persisted to disk until the backend accepts it.
struct QueuedSignup: Codable, Sendable, Equatable, Identifiable {
  /// Doubles as the idempotency key, so a retried delivery never creates a second signup.
  let id: UUID
  /// The normalized email address.
  let email: String
  /// The consent copy the customer agreed to, if the host app provided one.
  let consentText: String?
  /// When the email was collected, in milliseconds since the Unix epoch.
  let collectedAtMs: Int
  /// The number of failed delivery attempts in the current flush session.
  var sessionFailureCount: Int
  /// The earliest time to retry after a rate limit, in milliseconds since the Unix epoch.
  var nextRetryAtMs: Int?

  /// Creates a signup. A new random `id` is generated unless one is provided.
  init(
    id: UUID = UUID(),
    email: String,
    consentText: String?,
    collectedAtMs: Int,
    sessionFailureCount: Int = 0,
    nextRetryAtMs: Int? = nil
  ) {
    self.id = id
    self.email = email
    self.consentText = consentText
    self.collectedAtMs = collectedAtMs
    self.sessionFailureCount = sessionFailureCount
    self.nextRetryAtMs = nextRetryAtMs
  }
}
