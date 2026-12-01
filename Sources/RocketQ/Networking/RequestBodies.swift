import Foundation

/// The JSON body of `POST /v1/signups`.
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

/// The JSON body of `POST /v1/signals`.
struct SignalRequestBody: Encodable, Sendable {
  let name: String
  let appUserID: String
  let deviceID: String
  let environment: String
  let properties: [String: String]?
  let occurredAt: Int?

  enum CodingKeys: String, CodingKey {
    case name
    case appUserID = "app_user_id"
    case deviceID = "device_id"
    case environment
    case properties
    case occurredAt = "occurred_at"
  }
}

/// The JSON body the backend returns alongside client errors.
struct APIErrorResponse: Decodable, Sendable {
  let error: String
}
