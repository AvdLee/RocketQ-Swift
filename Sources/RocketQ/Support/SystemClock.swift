import Foundation

/// Suspends the caller for the given number of seconds. Injected so tests can run without real delays.
typealias SleepFunction = @Sendable (TimeInterval) async -> Void

/// Returns the current time as milliseconds since the Unix epoch. Injected so tests can control time.
typealias NowFunction = @Sendable () -> Int

/// The real-time implementations of the SDK's injectable time dependencies.
enum SystemClock {
  /// Sleeps using `Task.sleep`. Returns early (without throwing) when the surrounding task is cancelled.
  static let sleep: SleepFunction = { seconds in
    let nanoseconds = UInt64(max(0, seconds) * 1_000_000_000)
    try? await Task.sleep(nanoseconds: nanoseconds)
  }

  /// The current wall-clock time in milliseconds since the Unix epoch.
  static let nowMilliseconds: NowFunction = {
    Int(Date().timeIntervalSince1970 * 1000)
  }
}
