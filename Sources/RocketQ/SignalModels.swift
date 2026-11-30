import Foundation

struct QueuedSignal: Codable, Sendable, Equatable {
  let id: UUID
  let name: String
  let properties: [String: String]?
  let occurredAtMs: Int

  init(name: String, properties: [String: String]?, occurredAtMs: Int) {
    self.id = UUID()
    self.name = name
    self.properties = properties
    self.occurredAtMs = occurredAtMs
  }
}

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

enum SignalHTTPResult: Equatable, Sendable {
  case accepted
  case rateLimited(retryAfterSeconds: Int)
  case clientError(String)
  case serverError
  case networkError
}