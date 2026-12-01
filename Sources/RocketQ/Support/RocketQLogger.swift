import Foundation
import os

/// A thin wrapper around `os.Logger` that honours the configured ``LogLevel``.
///
/// Never log email addresses or other personal data through this type: messages are logged with public privacy.
struct RocketQLogger: Sendable {
  private static let subsystem = "app.rocketq.sdk"

  private let level: LogLevel
  private let log = os.Logger(subsystem: RocketQLogger.subsystem, category: "RocketQ")

  /// Creates a logger that emits messages at `level` or above.
  init(level: LogLevel) {
    self.level = level
  }

  /// Logs diagnostic details that are only useful while debugging the SDK.
  func debug(_ message: String) {
    guard shouldLog(.debug) else { return }
    log.debug("\(message, privacy: .public)")
  }

  /// Logs general information about SDK activity.
  func info(_ message: String) {
    guard shouldLog(.info) else { return }
    log.info("\(message, privacy: .public)")
  }

  /// Logs a recoverable problem, such as dropped input.
  func warning(_ message: String) {
    guard shouldLog(.warning) else { return }
    log.warning("\(message, privacy: .public)")
  }

  /// Logs a failure that prevents the SDK from doing its job.
  func error(_ message: String) {
    guard shouldLog(.error) else { return }
    log.error("\(message, privacy: .public)")
  }

  /// Whether a message at `messageLevel` passes the configured threshold.
  func shouldLog(_ messageLevel: LogLevel) -> Bool {
    guard level != .none else { return false }
    return messageLevel.severity >= level.severity
  }
}

extension LogLevel {
  /// Orders levels from most verbose to least verbose.
  fileprivate var severity: Int {
    switch self {
    case .debug: 0
    case .info: 1
    case .warning: 2
    case .error: 3
    case .none: 4
    }
  }
}
