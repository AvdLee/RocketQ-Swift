import Foundation

@testable import RocketQ

/// Replaces real sleeping in tests and remembers how long the code under test asked to wait.
final class SleepRecorder: Sendable {
  private let storage = Locked<[TimeInterval]>([])

  var values: [TimeInterval] { storage.withLock { $0 } }

  /// A `SleepFunction` that returns immediately.
  var sleep: SleepFunction {
    { [self] seconds in storage.withLock { $0.append(seconds) } }
  }
}
