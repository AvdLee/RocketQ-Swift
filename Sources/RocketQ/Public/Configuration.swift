import Foundation

/// Settings for the RocketQ SDK.
///
/// Pass a configuration to ``RocketQ/configure(_:revenueCat:)``. Most apps only need an API key, for which
/// ``RocketQ/configure(apiKey:revenueCat:logLevel:)`` is a shorter alternative.
public struct Configuration: Sendable {
  /// The RocketQ endpoint used when none is provided.
  public static let defaultEndpoint = URL(string: "https://dash.rocketq.app")!

  /// The prefix every RocketQ public API key starts with. Keys with another prefix disable the SDK.
  static let publicKeyPrefix = "rq_pub_"

  /// Your RocketQ public, write-only API key. It is safe to ship in your app binary.
  public var apiKey: String

  /// The base URL of the RocketQ API. Override it to point the SDK at a local or staging backend.
  public var endpoint: URL

  /// How verbose the SDK's `os.Logger` output is. Defaults to ``LogLevel/warning``.
  public var logLevel: LogLevel

  /// When `false`, the SDK stays completely inactive. Use it to switch RocketQ off for specific builds or users.
  public var isEnabled: Bool

  /// Creates a configuration.
  ///
  /// - Parameters:
  ///   - apiKey: Your RocketQ public API key, starting with `rq_pub_`.
  ///   - endpoint: The base URL of the RocketQ API. Defaults to ``defaultEndpoint``.
  ///   - logLevel: The logging verbosity. Defaults to ``LogLevel/warning``.
  ///   - isEnabled: Whether the SDK is active. Defaults to `true`.
  public init(
    apiKey: String,
    endpoint: URL = Configuration.defaultEndpoint,
    logLevel: LogLevel = .warning,
    isEnabled: Bool = true
  ) {
    self.apiKey = apiKey
    self.endpoint = endpoint
    self.logLevel = logLevel
    self.isEnabled = isEnabled
  }
}
