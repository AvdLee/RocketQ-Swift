import Foundation

struct APIClient: Sendable {
  private let session: URLSession
  private let logger: Logger
  private let apiKey: String
  private let endpoint: URL

  init(
    apiKey: String,
    endpoint: URL,
    logger: Logger,
    session: URLSession = .shared
  ) {
    self.apiKey = apiKey
    self.endpoint = endpoint
    self.logger = logger
    self.session = session
  }

  func submit(signup: QueuedSignup, appUserID: String, deviceID: String) async -> SignupHTTPResult {
    let url = endpoint.appendingPathComponent("v1").appendingPathComponent("signups")
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue(PlatformHeader.value, forHTTPHeaderField: "X-Platform")
    request.setValue(SDKVersion.version, forHTTPHeaderField: "X-Version")
    if let bundleID = Bundle.main.bundleIdentifier {
      request.setValue(bundleID, forHTTPHeaderField: "X-Client-Bundle-ID")
    }
    request.setValue(signup.id.uuidString.lowercased(), forHTTPHeaderField: "X-Idempotency-Key")

    #if DEBUG
      let environment = "debug"
    #else
      let environment = "release"
    #endif

    let body = SignupRequestBody(
      email: signup.email,
      appUserID: appUserID,
      deviceID: deviceID,
      environment: environment,
      consentText: signup.consentText,
      collectedAt: signup.collectedAtMs
    )

    do {
      request.httpBody = try JSONEncoder().encode(body)
    } catch {
      logger.error("Failed to encode signup body: \(error.localizedDescription)")
      return .networkError
    }

    do {
      let (data, response) = try await session.data(for: request)
      guard let http = response as? HTTPURLResponse else { return .networkError }
      switch http.statusCode {
      case 202:
        return .accepted
      case 429:
        let retryAfter = parseRetryAfter(http) ?? 60
        return .rateLimited(retryAfterSeconds: retryAfter)
      case 400, 401, 403, 404, 422:
        let message = decodeErrorMessage(data) ?? HTTPURLResponse.localizedString(forStatusCode: http.statusCode)
        return .clientError(message)
      case 500..<600:
        return .serverError
      default:
        return .serverError
      }
    } catch {
      logger.debug("Network error submitting signup: \(error.localizedDescription)")
      return .networkError
    }
  }

  private func parseRetryAfter(_ response: HTTPURLResponse) -> Int? {
    guard let value = response.value(forHTTPHeaderField: "Retry-After") else { return nil }
    return Int(value.trimmingCharacters(in: .whitespaces))
  }

  func submit(signal: QueuedSignal, appUserID: String, deviceID: String) async -> SignalHTTPResult {
    let url = endpoint.appendingPathComponent("v1").appendingPathComponent("signals")
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue(PlatformHeader.value, forHTTPHeaderField: "X-Platform")
    request.setValue(SDKVersion.version, forHTTPHeaderField: "X-Version")
    if let bundleID = Bundle.main.bundleIdentifier {
      request.setValue(bundleID, forHTTPHeaderField: "X-Client-Bundle-ID")
    }
    request.setValue(signal.id.uuidString.lowercased(), forHTTPHeaderField: "X-Idempotency-Key")

    #if DEBUG
      let environment = "debug"
    #else
      let environment = "release"
    #endif

    let body = SignalRequestBody(
      name: signal.name,
      appUserID: appUserID,
      deviceID: deviceID,
      environment: environment,
      properties: signal.properties,
      occurredAt: signal.occurredAtMs
    )

    do {
      request.httpBody = try JSONEncoder().encode(body)
    } catch {
      logger.error("Failed to encode signal body: \(error.localizedDescription)")
      return .networkError
    }

    do {
      let (data, response) = try await session.data(for: request)
      guard let http = response as? HTTPURLResponse else { return .networkError }
      switch http.statusCode {
      case 202:
        return .accepted
      case 429:
        let retryAfter = parseRetryAfter(http) ?? 60
        return .rateLimited(retryAfterSeconds: retryAfter)
      case 400, 401, 403, 404, 422:
        let message = decodeErrorMessage(data) ?? HTTPURLResponse.localizedString(forStatusCode: http.statusCode)
        return .clientError(message)
      case 500..<600:
        return .serverError
      default:
        return .serverError
      }
    } catch {
      logger.debug("Network error submitting signal: \(error.localizedDescription)")
      return .networkError
    }
  }

  private func decodeErrorMessage(_ data: Data) -> String? {
    try? JSONDecoder().decode(SignupErrorResponse.self, from: data).error
  }
}