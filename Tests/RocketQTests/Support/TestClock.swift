import Foundation

@testable import RocketQ

/// A manually advanced clock, in milliseconds since the Unix epoch.
final class TestClock: Sendable {
  private let storage: Locked<Int>

  init(startMs: Int = 1_700_000_000_000) {
    storage = Locked(startMs)
  }

  func nowMs() -> Int {
    storage.withLock { $0 }
  }

  func advance(ms: Int) {
    storage.withLock { $0 += ms }
  }

  /// A `NowFunction` backed by this clock.
  var now: NowFunction {
    { [self] in nowMs() }
  }
}
