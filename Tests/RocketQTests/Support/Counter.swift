import Foundation

@testable import RocketQ

/// A thread-safe counter for use inside `@Sendable` stub handlers.
final class Counter: Sendable {
  private let storage = Locked(0)

  var value: Int { storage.withLock { $0 } }

  func increment() {
    storage.withLock { $0 += 1 }
  }
}
