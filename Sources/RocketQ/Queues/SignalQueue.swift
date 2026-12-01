import Foundation

/// An in-memory, retrying queue of in-app signals.
///
/// Unlike signups, signals are not persisted: they are lightweight analytics-style events, and losing the few that are
/// still pending when the app is terminated is an accepted trade-off. When the queue is full the oldest signal is dropped.
actor SignalQueue {
  /// The maximum number of pending signals.
  static let maxQueued = 200

  private var signals: [QueuedSignal] = []
  private let apiClient: APIClient
  private let revenueCat: any RevenueCatBridge
  private let deviceIdentity: DeviceIdentity
  private let logger: RocketQLogger
  private let sleep: SleepFunction
  private let now: NowFunction
  private var isFlushing = false

  /// Creates an empty queue.
  init(
    apiClient: APIClient,
    revenueCat: any RevenueCatBridge,
    deviceIdentity: DeviceIdentity,
    logger: RocketQLogger,
    sleep: @escaping SleepFunction = SystemClock.sleep,
    now: @escaping NowFunction = SystemClock.nowMilliseconds
  ) {
    self.apiClient = apiClient
    self.revenueCat = revenueCat
    self.deviceIdentity = deviceIdentity
    self.logger = logger
    self.sleep = sleep
    self.now = now
  }

  /// Adds a signal to the queue and starts a delivery attempt.
  func enqueue(name: String, properties: [String: String]?) {
    if signals.count >= Self.maxQueued {
      signals.removeFirst()
    }
    signals.append(QueuedSignal(name: name, properties: properties, occurredAtMs: now()))
    Task { await flush() }
  }

  /// The number of signals that have not been delivered yet.
  func pendingCount() -> Int {
    signals.count
  }

  /// Attempts to deliver pending signals in order, stopping at the first transport failure or rate limit.
  func flush() async {
    guard !isFlushing else { return }
    isFlushing = true
    defer { isFlushing = false }

    guard revenueCat.isConfigured, let appUserID = revenueCat.appUserID else {
      logger.debug("Skipping signal flush: RevenueCat appUserID is unavailable")
      return
    }

    let deviceID = deviceIdentity.deviceID()

    while let signal = signals.first {
      switch await apiClient.submit(signal: signal, appUserID: appUserID, deviceID: deviceID) {
      case .accepted:
        remove(signal.id)
      case .rateLimited(let seconds):
        logger.debug("Signal rate limited; retry in \(seconds)s")
        await sleep(TimeInterval(seconds))
        return
      case .clientError(let message):
        logger.warning("Dropped signal after client error: \(message)")
        remove(signal.id)
      case .serverError, .networkError:
        logger.debug("Signal flush paused after transport error")
        return
      }
    }
  }

  /// Removes by identifier: the queue can shift while a delivery is suspended, so the first element may have changed.
  private func remove(_ id: UUID) {
    signals.removeAll { $0.id == id }
  }
}
