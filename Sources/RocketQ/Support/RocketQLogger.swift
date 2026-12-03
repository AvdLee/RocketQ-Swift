import Foundation
import os

/// A thin wrapper around `os.Logger` that honours the configured ``LogLevel``.
///
/// Never log email addresses or other personal data through this type: messages are logged with public privacy.
/// As a safety net for text the SDK does not control (such as server error messages), any word containing `@` is
/// replaced with `<redacted>` before it is logged.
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
		log.debug("\(Self.redacted(message), privacy: .public)")
	}

	/// Logs a recoverable problem, such as dropped input.
	func warning(_ message: String) {
		guard shouldLog(.warning) else { return }
		log.warning("\(Self.redacted(message), privacy: .public)")
	}

	/// Logs a failure that prevents the SDK from doing its job.
	func error(_ message: String) {
		guard shouldLog(.error) else { return }
		log.error("\(Self.redacted(message), privacy: .public)")
	}

	/// Replaces every whitespace-separated word that looks like an email address with `<redacted>`.
	static func redacted(_ message: String) -> String {
		guard message.contains("@") else { return message }
		return message.split(separator: " ", omittingEmptySubsequences: false)
			.map { $0.contains("@") ? "<redacted>" : String($0) }
			.joined(separator: " ")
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
		case .warning: 1
		case .error: 2
		case .none: 3
		}
	}
}
