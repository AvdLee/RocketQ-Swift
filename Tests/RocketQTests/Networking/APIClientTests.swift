import Foundation
import Testing

@testable import RocketQ

@Suite("APIClient")
struct APIClientTests {
  private let recorder = RequestRecorder()

  private func makeClient(responding response: StubResponse = .accepted) -> APIClient {
    let recorder = recorder
    let endpoint = StubURLProtocol.register { request in
      recorder.record(request)
      return response
    }
    return .forTesting(endpoint: endpoint)
  }

  private func submit(_ client: APIClient, signup: QueuedSignup? = nil) async -> APIResult {
    let signup = signup ?? QueuedSignup(email: "user@example.com", consentText: nil, collectedAtMs: 123)
    return await client.submit(signup: signup, appUserID: "rc_1", deviceID: "dev_1")
  }

  @Test("Signup requests carry the expected headers and body")
  func signupRequestShape() async throws {
    let client = makeClient()
    let signup = QueuedSignup(email: "user@example.com", consentText: "ok", collectedAtMs: 123)

    let result = await submit(client, signup: signup)
    #expect(result == .accepted)

    let request = try #require(recorder.last)
    #expect(request.httpMethod == "POST")
    #expect(request.url?.path == "/v1/signups")
    #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer rq_pub_test")
    #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
    #expect(request.value(forHTTPHeaderField: "X-Platform") == ClientMetadata.platform)
    #expect(request.value(forHTTPHeaderField: "X-Version") == SDKVersion.version)
    #expect(request.value(forHTTPHeaderField: "X-Idempotency-Key") == signup.id.uuidString.lowercased())

    let body = try #require(request.jsonBody)
    #expect(body["email"] as? String == "user@example.com")
    #expect(body["app_user_id"] as? String == "rc_1")
    #expect(body["device_id"] as? String == "dev_1")
    #expect(body["consent_text"] as? String == "ok")
    #expect(body["collected_at"] as? Int == 123)
    #expect(body["environment"] as? String == ClientMetadata.environment)
  }

  @Test("Signal requests go to /v1/signals with the signal payload")
  func signalRequestShape() async throws {
    let client = makeClient()
    let signal = QueuedSignal(name: "first_export", properties: ["codec": "hevc"], occurredAtMs: 456)

    let result = await client.submit(signal: signal, appUserID: "rc_1", deviceID: "dev_1")
    #expect(result == .accepted)

    let request = try #require(recorder.last)
    #expect(request.url?.path == "/v1/signals")
    #expect(request.value(forHTTPHeaderField: "X-Idempotency-Key") == signal.id.uuidString.lowercased())

    let body = try #require(request.jsonBody)
    #expect(body["name"] as? String == "first_export")
    #expect(body["properties"] as? [String: String] == ["codec": "hevc"])
    #expect(body["occurred_at"] as? Int == 456)
  }

  @Test("Client error statuses surface the server's error message", arguments: [400, 401, 403, 404, 422])
  func clientErrors(status: Int) async {
    let client = makeClient(responding: .clientError(status: status, message: "nope"))
    #expect(await submit(client) == .clientError("nope"))
  }

  @Test("Client errors without a JSON body fall back to the HTTP status text")
  func clientErrorWithoutBody() async {
    let client = makeClient(responding: StubResponse(status: 400))
    #expect(await submit(client) == .clientError(HTTPURLResponse.localizedString(forStatusCode: 400)))
  }

  @Test("Unexpected statuses are treated as retryable server errors", arguments: [200, 302, 409, 500, 503])
  func retryableStatuses(status: Int) async {
    let client = makeClient(responding: StubResponse(status: status))
    #expect(await submit(client) == .serverError)
  }

  @Test("Rate limiting honours Retry-After", arguments: [("30", 30), (" 12 ", 12)])
  func retryAfterIsParsed(header: String, expected: Int) async {
    let client = makeClient(responding: .rateLimited(retryAfter: header))
    #expect(await submit(client) == .rateLimited(retryAfterSeconds: expected))
  }

  @Test("Rate limiting falls back to a default when Retry-After is missing or malformed", arguments: [nil, "soon"])
  func retryAfterFallback(header: String?) async {
    let client = makeClient(responding: .rateLimited(retryAfter: header))
    #expect(await submit(client) == .rateLimited(retryAfterSeconds: APIClient.defaultRetryAfterSeconds))
  }

  @Test("Excessive Retry-After values are clamped")
  func retryAfterIsClamped() async {
    let client = makeClient(responding: .rateLimited(retryAfter: "999999999"))
    #expect(await submit(client) == .rateLimited(retryAfterSeconds: APIClient.maxRetryAfterSeconds))
  }

  @Test("Transport failures map to a network error")
  func transportFailure() async {
    let endpoint = StubURLProtocol.register { _ in throw URLError(.notConnectedToInternet) }
    let client = APIClient.forTesting(endpoint: endpoint)
    #expect(await submit(client) == .networkError)
  }
}
