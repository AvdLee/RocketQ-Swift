import Foundation
import os

struct Logger: Sendable {
  private let level: LogLevel

  init(level: LogLevel) {
    self.level = level
  }

  private let log = os.Logger(subsystem: "com.rockettools.RocketSales", category: "RocketSales")

  func debug(_ message: String) {
    guard shouldLog(.debug) else { return }
    log.debug("\(message, privacy: .public)")
  }

  func info(_ message: String) {
    guard shouldLog(.info) else { return }
    log.info("\(message, privacy: .public)")
  }

  func warning(_ message: String) {
    guard shouldLog(.warning) else { return }
    log.warning("\(message, privacy: .public)")
  }

  func error(_ message: String) {
    guard shouldLog(.error) else { return }
    log.error("\(message, privacy: .public)")
  }

  private func shouldLog(_ messageLevel: LogLevel) -> Bool {
    guard level != .none else { return false }
    let order: [LogLevel] = [.debug, .info, .warning, .error, .none]
    guard let messageIndex = order.firstIndex(of: messageLevel),
          let configuredIndex = order.firstIndex(of: level) else {
      return false
    }
    return messageIndex >= configuredIndex
  }
}