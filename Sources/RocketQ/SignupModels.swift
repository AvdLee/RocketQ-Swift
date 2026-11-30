import Foundation

struct QueuedSignup: Codable, Sendable, Equatable, Identifiable {
  let id: UUID
  let email: String
  let consentText: String?
  let collectedAtMs: Int
  var sessionFailureCount: Int
  var nextRetryAtMs: Int?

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

struct SignupRequestBody: Encodable, Sendable {
  let email: String
  let appUserID: String
  let deviceID: String
  let environment: String
  let consentText: String?
  let collectedAt: Int

  enum CodingKeys: String, CodingKey {
    case email
    case appUserID = "app_user_id"
    case deviceID = "device_id"
    case environment
    case consentText = "consent_text"
    case collectedAt = "collected_at"
  }
}

struct SignupErrorResponse: Decodable, Sendable {
  let error: String
}

enum SignupHTTPResult: Sendable, Equatable {
  case accepted
  case clientError(String)
  case rateLimited(retryAfterSeconds: Int)
  case serverError
  case networkError
}