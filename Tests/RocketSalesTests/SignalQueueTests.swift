import Foundation
import Testing
@testable import RocketSales

@Suite(.serialized)
struct SignalQueueTests {
  @Test func enqueueLifecycleUsesStandardNames() async throws {
    let captured = RequestCapture()
    StubURLProtocol.requestHandler = { request in
      captured.request = request
      return (HTTPURLResponse(url: request.url!, statusCode: 202, httpVersion: nil, headerFields: nil)!, Data())
    }

    let client = APIClient(
      apiKey: "rs_pub_test",
      endpoint: URL(string: "https://sales.example.test")!,
      logger: Logger(level: .none),
      session: TestURLSessionFactory.make()
    )
    let queue = SignalQueue(
      apiClient: client,
      revenueCat: FakeRevenueCatBridge(appUserID: "rc_1"),
      deviceIdentity: DeviceIdentity(),
      logger: Logger(level: .none),
      sleep: { _ in }
    )

    await queue.enqueueLifecycle(name: StandardSignals.didBecomeActive)
    await queue.flush()

    let request = try #require(captured.request)
    #expect(request.url?.path == "/v1/signals")
    let bodyData = try #require(request.httpBody)
    let json = try JSONSerialization.jsonObject(with: bodyData) as? [String: Any]
    #expect(json?["name"] as? String == StandardSignals.didBecomeActive)
  }
}

private final class RequestCapture: @unchecked Sendable {
  var request: URLRequest?
}