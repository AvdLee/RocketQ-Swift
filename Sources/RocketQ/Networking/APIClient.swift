import Foundation

/// A small HTTP client for the RocketQ API.
///
/// The client never throws: every outcome is mapped to an ``APIResult`` so the queues can decide what to do next.
struct APIClient: Sendable {
  /// The retry delay used when a 429 response carries no usable `Retry-After` header.
  static let defaultRetryAfterSeconds = 60

  /// The longest `Retry-After` the client honours (one hour), so a misbehaving server cannot stall delivery for days.
  static let maxRetryAfterSeconds = 3_600

  private let session: URLSession
  private let logger: RocketQLogger
  private let apiKey: String
  private let endpoint: URL

  /// Creates a client that talks to `endpoint` using `apiKey`.
  init(
    apiKey: String,
    endpoint: URL,
    logger: RocketQLogger,
    session: URLSession = .shared
  ) {
    self.apiKey = apiKey
    self.endpoint = endpoint
    self.logger = logger
    self.session = session
  }

  /// Delivers a queued signup to `POST /v1/signups`.
  func submit(signup: QueuedSignup, appUserID: String, deviceID: String) async -> APIResult {
    let body = SignupRequestBody(
      email: signup.email,
      appUserID: appUserID,
      deviceID: deviceID,
      environment: ClientMetadata.environment,
      consentText: signup.consentText,
      collectedAt: signup.collectedAtMs
    )
    return await post(body, to: "signups", idempotencyKey: signup.id)
  }

  /// Delivers a queued signal to `POST /v1/signals`.
  func submit(signal: QueuedSignal, appUserID: String, deviceID: String) async -> APIResult {
    let body = SignalRequestBody(
      name: signal.name,
      appUserID: appUserID,
      deviceID: deviceID,
      environment: ClientMetadata.environment,
      properties: signal.properties,
      occurredAt: signal.occurredAtMs
    )
    return await post(body, to: "signals", idempotencyKey: signal.id)
  }

  private func post(_ body: some Encodable, to resource: String, idempotencyKey: UUID) async -> APIResult {
    var request = URLRequest(url: endpoint.appendingPathComponent("v1").appendingPathComponent(resource))
    request.httpMethod = "POST"
    request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue(ClientMetadata.platform, forHTTPHeaderField: "X-Platform")
    request.setValue(SDKVersion.version, forHTTPHeaderField: "X-Version")
    request.setValue(idempotencyKey.uuidString.lowercased(), forHTTPHeaderField: "X-Idempotency-Key")
    if let bundleID = Bundle.main.bundleIdentifier {
      request.setValue(bundleID, forHTTPHeaderField: "X-Client-Bundle-ID")
    }

    do {
      request.httpBody = try JSONEncoder().encode(body)
    } catch {
      logger.error("Failed to encode \(resource) body: \(error.localizedDescription)")
      return .networkError
    }

    do {
      let (data, response) = try await session.data(for: request)
      guard let http = response as? HTTPURLResponse else { return .networkError }
      return result(for: http, data: data)
    } catch {
      logger.debug("Network error submitting \(resource): \(error.localizedDescription)")
      return .networkError
    }
  }

  /// Maps an HTTP response to an ``APIResult``. Any status that is not explicitly handled is treated as retryable.
  private func result(for response: HTTPURLResponse, data: Data) -> APIResult {
    switch response.statusCode {
    case 202:
      return .accepted
    case 429:
      return .rateLimited(retryAfterSeconds: retryAfterSeconds(in: response) ?? Self.defaultRetryAfterSeconds)
    case 400, 401, 403, 404, 422:
      let message =
        errorMessage(in: data) ?? HTTPURLResponse.localizedString(forStatusCode: response.statusCode)
      return .clientError(message)
    default:
      return .serverError
    }
  }

  private func retryAfterSeconds(in response: HTTPURLResponse) -> Int? {
    guard let value = response.value(forHTTPHeaderField: "Retry-After") else { return nil }
    guard let seconds = Int(value.trimmingCharacters(in: .whitespaces)) else { return nil }
    return min(max(seconds, 0), Self.maxRetryAfterSeconds)
  }

  private func errorMessage(in data: Data) -> String? {
    try? JSONDecoder().decode(APIErrorResponse.self, from: data).error
  }
}
