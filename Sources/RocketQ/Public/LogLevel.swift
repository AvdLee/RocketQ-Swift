/// The verbosity of RocketQ's `os.Logger` output.
///
/// Levels are ordered from most to least verbose. A message is logged when its level is at or above the configured one.
public enum LogLevel: Sendable {
  /// Everything, including network and queue diagnostics.
  case debug
  /// General information about SDK activity.
  case info
  /// Recoverable problems, such as invalid input that was dropped.
  case warning
  /// Failures that prevent the SDK from working, such as a missing RevenueCat configuration.
  case error
  /// Disables all logging.
  case none
}
