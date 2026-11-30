import Foundation

final class SleepRecorder: @unchecked Sendable {
  private let lock = NSLock()
  private(set) var values: [TimeInterval] = []

  func record(_ seconds: TimeInterval) {
    lock.lock()
    values.append(seconds)
    lock.unlock()
  }
}

final class CounterBox: @unchecked Sendable {
  private let lock = NSLock()
  private(set) var value = 0

  func increment() {
    lock.lock()
    value += 1
    lock.unlock()
  }
}

final class TestClock: @unchecked Sendable {
  private let lock = NSLock()
  private var currentMs = 1_700_000_000_000

  func nowMs() -> Int {
    lock.lock()
    defer { lock.unlock() }
    return currentMs
  }

  func advance(ms: Int) {
    lock.lock()
    currentMs += ms
    lock.unlock()
  }
}