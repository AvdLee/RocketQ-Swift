import Foundation

/// A lock-protected box that makes mutable state safe to share across isolation domains.
///
/// `Mutex` from the `Synchronization` framework would be the natural choice, but it requires iOS 18 / macOS 15,
/// while RocketQ supports iOS 15 and macOS 12. This wrapper offers the same `withLock` shape, so migrating
/// once the deployment targets allow it is a mechanical change.
///
/// The value is only reachable inside `withLock`, which is what makes the `@unchecked Sendable` conformance sound.
/// Do not let non-`Sendable` references escape from the closure.
final class Locked<Value>: @unchecked Sendable {
  private let lock = NSLock()
  private var value: Value

  /// Creates a box protecting `value`.
  init(_ value: Value) {
    self.value = value
  }

  /// Runs `body` with exclusive access to the protected value and returns its result.
  func withLock<Result>(_ body: (inout Value) throws -> Result) rethrows -> Result {
    lock.lock()
    defer { lock.unlock() }
    return try body(&value)
  }
}
