import Foundation
import Testing
@testable import RocketSales

@Suite(.serialized)
struct APIClientTests {
  @Test func sendsExpectedHeadersAndBody() async throws {
  let captured = CapturedRequestBox()
    StubURLProtocol.requestHandler = { request in
      captured.request = request
      let body = #"{"email":"user@example.com","app_user_id":"rc_1","device_id":"dev_1","environment":"debug","consent_text":"ok","collected_at":123}"#.data(using: .utf8)!
      return (HTTPURLResponse(url: request.url!, statusCode: 202, httpVersion: nil, headerFields: nil)!, body)
    }

    let client = APIClient(
      apiKey: "rs_pub_test",
      endpoint: URL(string: "https://sales.example.test")!,
      logger: Logger(level: .none),
      session: TestURLSessionFactory.make()
    )

    let signup = QueuedSignup(email: "user@example.com", consentText: "ok", collectedAtMs: 123)
    let result = await client.submit(signup: signup, appUserID: "rc_1", deviceID: "dev_1")
    #expect(result == .accepted)

    let request = try #require(captured.request)
    #expect(request.httpMethod == "POST")
    #expect(request.url?.absoluteString == "https://sales.example.test/v1/signups")
    #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer rs_pub_test")
    #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
    #expect(request.value(forHTTPHeaderField: "X-Platform") == "macos")
    #expect(request.value(forHTTPHeaderField: "X-Version") == "0.3.0")
    #expect(request.value(forHTTPHeaderField: "X-Idempotency-Key") == signup.id.uuidString.lowercased())

    let bodyData = try #require(requestBodyData(from: request))
    let json = try JSONSerialization.jsonObject(with: bodyData) as? [String: Any]
    let decoded = try #require(json)
    #expect(decoded["email"] as? String == "user@example.com")
    #expect(decoded["app_user_id"] as? String == "rc_1")
    #expect(decoded["device_id"] as? String == "dev_1")
    #expect(decoded["consent_text"] as? String == "ok")
    #expect(decoded["collected_at"] as? Int == 123)
    #expect(decoded["environment"] as? String == "debug")
  }
}

private final class CapturedRequestBox: @unchecked Sendable {
  var request: URLRequest?
}

private func requestBodyData(from request: URLRequest) -> Data? {
  if let body = request.httpBody {
    return body
  }
  guard let stream = request.httpBodyStream else { return nil }
  stream.open()
  defer { stream.close() }
  var data = Data()
  let bufferSize = 1_024
  let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: bufferSize)
  defer { buffer.deallocate() }
  while stream.hasBytesAvailable {
    let read = stream.read(buffer, maxLength: bufferSize)
    if read <= 0 { break }
    data.append(buffer, count: read)
  }
  return data
}