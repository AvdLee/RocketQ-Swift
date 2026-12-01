import Foundation

@testable import RocketQ

/// Polls `condition` until it returns `true` or the timeout elapses.
///
/// The SDK delivers work from detached tasks, so tests wait for the observable outcome instead of sleeping for a
/// fixed time. Returns whether the condition was met.
func waitUntil(
  timeout: TimeInterval = 5,
  _ condition: @Sendable () async -> Bool
) async -> Bool {
  let deadline = Date().addingTimeInterval(timeout)
  while Date() < deadline {
    if await condition() { return true }
    try? await Task.sleep(nanoseconds: 5_000_000)
  }
  return await condition()
}

/// Gives fire-and-forget work a moment to run, for tests that assert that *nothing* happens.
func settle() async {
  try? await Task.sleep(nanoseconds: 100_000_000)
}

/// A unique, empty directory in the temporary directory.
func makeTemporaryDirectory() -> URL {
  FileManager.default.temporaryDirectory.appendingPathComponent("RocketQTests-\(UUID().uuidString)", isDirectory: true)
}

extension DeviceIdentity {
  /// An identity that does not touch the Keychain item used by real installs.
  static func forTesting(service: String = "app.rocketq.sdk.tests") -> DeviceIdentity {
    DeviceIdentity(service: service)
  }
}

extension APIClient {
  /// A client that talks to a stubbed endpoint.
  static func forTesting(endpoint: URL, apiKey: String = "rq_pub_test") -> APIClient {
    APIClient(
      apiKey: apiKey,
      endpoint: endpoint,
      logger: RocketQLogger(level: .none),
      session: StubURLProtocol.makeSession()
    )
  }
}
