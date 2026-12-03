import Testing

@testable import RocketQ

@Suite("RocketQLogger")
struct RocketQLoggerTests {
	@Test(
		"Messages are logged at or above the configured level",
		arguments: [
			(LogLevel.debug, LogLevel.debug, true),
			(.debug, .error, true),
			(.warning, .debug, false),
			(.warning, .warning, true),
			(.warning, .error, true),
			(.error, .warning, false),
			(.none, .error, false),
			(.none, .debug, false),
		]
	)
	func threshold(configured: LogLevel, message: LogLevel, expected: Bool) {
		#expect(RocketQLogger(level: configured).shouldLog(message) == expected)
	}

	@Test(
		"Words that look like email addresses are redacted",
		arguments: [
			("Signup rejected", "Signup rejected"),
			("Invalid email: jane@example.com", "Invalid email: <redacted>"),
			("a@b.co and c@d.nl", "<redacted> and <redacted>"),
		]
	)
	func redaction(message: String, expected: String) {
		#expect(RocketQLogger.redacted(message) == expected)
	}
}
