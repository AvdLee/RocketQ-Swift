import Testing

@testable import RocketQ

@Suite("RocketQLogger")
struct RocketQLoggerTests {
  @Test(
    "Messages are logged at or above the configured level",
    arguments: [
      (LogLevel.debug, LogLevel.debug, true),
      (.debug, .error, true),
      (.warning, .info, false),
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
}
