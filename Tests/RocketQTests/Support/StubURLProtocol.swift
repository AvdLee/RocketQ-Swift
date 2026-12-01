import Foundation

@testable import RocketQ

/// A canned HTTP response returned by a ``StubURLProtocol`` handler.
struct StubResponse: Sendable {
  var status: Int
  var headers: [String: String]?
  var body: Data

  init(status: Int, headers: [String: String]? = nil, body: Data = Data()) {
    self.status = status
    self.headers = headers
    self.body = body
  }

  static let accepted = StubResponse(status: 202)
  static let serverError = StubResponse(status: 500)

  static func rateLimited(retryAfter: String? = "30") -> StubResponse {
    StubResponse(status: 429, headers: retryAfter.map { ["Retry-After": $0] })
  }

  static func clientError(status: Int = 400, message: String = "invalid") -> StubResponse {
    StubResponse(status: status, body: Data(#"{"error":"\#(message)"}"#.utf8))
  }
}

/// Intercepts `URLSession` traffic and answers it with registered handlers.
///
/// Every registration gets its own unique host, so tests never share handlers and can run in parallel.
final class StubURLProtocol: URLProtocol, @unchecked Sendable {
  typealias Handler = @Sendable (URLRequest) throws -> StubResponse

  private static let handlers = Locked<[String: Handler]>([:])

  /// Registers `handler` and returns the endpoint URL that routes to it.
  static func register(_ handler: @escaping Handler) -> URL {
    let host = "\(UUID().uuidString.lowercased()).rocketq.test"
    handlers.withLock { $0[host] = handler }
    return URL(string: "https://\(host)")!
  }

  /// Creates a session whose traffic is intercepted by this protocol.
  static func makeSession() -> URLSession {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [StubURLProtocol.self]
    return URLSession(configuration: configuration)
  }

  override static func canInit(with request: URLRequest) -> Bool {
    true
  }

  override static func canonicalRequest(for request: URLRequest) -> URLRequest {
    request
  }

  override func startLoading() {
    guard let url = request.url, let host = url.host,
      let handler = Self.handlers.withLock({ $0[host] })
    else {
      client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
      return
    }
    do {
      let stub = try handler(request)
      let response = HTTPURLResponse(url: url, statusCode: stub.status, httpVersion: nil, headerFields: stub.headers)!
      client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
      client?.urlProtocol(self, didLoad: stub.body)
      client?.urlProtocolDidFinishLoading(self)
    } catch {
      client?.urlProtocol(self, didFailWithError: error)
    }
  }

  override func stopLoading() {}
}
