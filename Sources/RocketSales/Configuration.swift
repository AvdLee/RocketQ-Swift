import Foundation

public struct Configuration: Sendable {
  public var apiKey: String
  public var endpoint: URL
  public var logLevel: LogLevel
  public var isEnabled: Bool

  public init(
    apiKey: String,
    endpoint: URL = URL(string: "https://sales.rockettools.app")!,
    logLevel: LogLevel = .warning,
    isEnabled: Bool = true
  ) {
    self.apiKey = apiKey
    self.endpoint = endpoint
    self.logLevel = logLevel
    self.isEnabled = isEnabled
  }
}