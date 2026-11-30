import Foundation

public struct Configuration: Sendable {
  public var apiKey: String
  public var endpoint: URL
  public var logLevel: LogLevel
  public var isEnabled: Bool
  /// Posts `app.didBecomeActive` and `app.didEnterBackground` when the app foregrounds or backgrounds.
  public var trackAppLifecycle: Bool

  public init(
    apiKey: String,
    endpoint: URL = URL(string: "https://sales.rockettools.app")!,
    logLevel: LogLevel = .warning,
    isEnabled: Bool = true,
    trackAppLifecycle: Bool = true
  ) {
    self.apiKey = apiKey
    self.endpoint = endpoint
    self.logLevel = logLevel
    self.isEnabled = isEnabled
    self.trackAppLifecycle = trackAppLifecycle
  }
}