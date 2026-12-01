import Foundation

/// A persistent, retrying queue of email signups.
///
/// Signups are written to disk before the first delivery attempt and removed only once the backend accepted
/// or permanently rejected them. Delivery is retried when the app foregrounds, backgrounds, or regains a network path.
///
/// Delivery rules per signup:
/// - `accepted` and `clientError` remove the signup (a client error will never succeed on retry).
/// - `rateLimited` keeps the signup and delays it until the server-provided retry time.
/// - `serverError` and `networkError` retry with exponential backoff, up to ``maxSessionFailures`` attempts per flush.
actor SignupQueue {
  /// The maximum number of pending signups. The oldest entries are dropped beyond this limit.
  static let maxQueued = 50

  /// The number of consecutive failures after which a signup is skipped for the rest of the current flush.
  static let maxSessionFailures = 6

  /// The upper bound for the exponential backoff between retries, in seconds.
  static let maxBackoffSeconds = 60.0

  private var signups: [QueuedSignup]
  private let storage: SignupQueueStorage
  private let apiClient: APIClient
  private let revenueCat: any RevenueCatBridge
  private let deviceIdentity: DeviceIdentity
  private let logger: RocketQLogger
  private let sleep: SleepFunction
  private let now: NowFunction
  private var isFlushing = false
  private var flushWaiters: [CheckedContinuation<Void, Never>] = []
  private var lifecycleObserver: AppLifecycleObserver?
  private var networkObserver: NetworkPathObserver?

  /// Creates a queue and loads any signups persisted by a previous session.
  init(
    storage: SignupQueueStorage,
    apiClient: APIClient,
    revenueCat: any RevenueCatBridge,
    deviceIdentity: DeviceIdentity,
    logger: RocketQLogger,
    sleep: @escaping SleepFunction = SystemClock.sleep,
    now: @escaping NowFunction = SystemClock.nowMilliseconds
  ) {
    self.storage = storage
    self.apiClient = apiClient
    self.revenueCat = revenueCat
    self.deviceIdentity = deviceIdentity
    self.logger = logger
    self.sleep = sleep
    self.now = now
    self.signups = storage.load()
  }

  /// Starts flushing when the app foregrounds, backgrounds, or the network becomes reachable.
  func startLifecycleObservation() {
    let triggerFlush: @Sendable () -> Void = { [weak self] in
      Task { await self?.flush() }
    }
    networkObserver = NetworkPathObserver(onPathSatisfied: triggerFlush)
    lifecycleObserver = AppLifecycleObserver(
      onDidBecomeActive: triggerFlush,
      onDidEnterBackground: triggerFlush
    )
  }

  /// Adds a signup to the queue, persists it, and starts a delivery attempt.
  func enqueue(email: String, consentText: String?) {
    signups.append(QueuedSignup(email: email, consentText: consentText, collectedAtMs: now()))
    if signups.count > Self.maxQueued {
      let overflow = signups.count - Self.maxQueued
      signups.removeFirst(overflow)
      logger.warning("Signup queue full; dropped \(overflow) oldest entries")
    }
    persist()
    Task { await flush() }
  }

  /// The number of signups that have not been delivered yet.
  func pendingCount() -> Int {
    signups.count
  }

  /// A snapshot of the signups that have not been delivered yet.
  func pendingSignups() -> [QueuedSignup] {
    signups
  }

  /// Attempts to deliver every pending signup that is due.
  ///
  /// Calls made while a flush is already running wait for it to finish and then flush again, so a signup that was
  /// enqueued mid-flush is never left behind.
  func flush() async {
    if isFlushing {
      await withCheckedContinuation { flushWaiters.append($0) }
      await flush()
      return
    }
    isFlushing = true
    defer {
      isFlushing = false
      let waiters = flushWaiters
      flushWaiters.removeAll()
      for waiter in waiters {
        waiter.resume()
      }
    }

    resetExhaustedRetryBudgets()

    // Iterate over identifiers rather than indices: the queue can change while a delivery is suspended.
    for id in signups.map(\.id) {
      await deliverIfDue(id)
    }
  }

  /// The delay before the next retry after `failureCount` consecutive failures: 1s, 2s, 4s, … capped at one minute.
  static func backoffDelay(afterFailures failureCount: Int) -> TimeInterval {
    min(pow(2.0, Double(failureCount - 1)), maxBackoffSeconds)
  }

  /// Gives signups that exhausted their retries in an earlier flush a fresh budget.
  private func resetExhaustedRetryBudgets() {
    for index in signups.indices where signups[index].sessionFailureCount >= Self.maxSessionFailures {
      signups[index].sessionFailureCount = 0
      signups[index].nextRetryAtMs = nil
    }
  }

  private func deliverIfDue(_ id: UUID) async {
    guard let signup = signups.first(where: { $0.id == id }) else { return }

    if let retryAt = signup.nextRetryAtMs, retryAt > now() {
      return
    }
    guard let appUserID = revenueCat.appUserID else {
      logger.error("Skipping signup flush: RevenueCat appUserID is unavailable")
      return
    }

    await deliver(signup, appUserID: appUserID, deviceID: deviceIdentity.deviceID())
  }

  /// Submits `signup` and applies the result, retrying transport failures with backoff.
  private func deliver(_ signup: QueuedSignup, appUserID: String, deviceID: String) async {
    var signup = signup
    while true {
      switch await apiClient.submit(signup: signup, appUserID: appUserID, deviceID: deviceID) {
      case .accepted:
        remove(signup.id)
        return
      case .clientError(let message):
        logger.error("Signup rejected: \(message)")
        remove(signup.id)
        return
      case .rateLimited(let seconds):
        signup.nextRetryAtMs = now() + seconds * 1000
        update(signup)
        return
      case .serverError, .networkError:
        signup.sessionFailureCount += 1
        guard update(signup), signup.sessionFailureCount < Self.maxSessionFailures else { return }
        await sleep(Self.backoffDelay(afterFailures: signup.sessionFailureCount))
      }
    }
  }

  private func remove(_ id: UUID) {
    signups.removeAll { $0.id == id }
    persist()
  }

  /// Replaces the stored copy of `signup`. Returns `false` when it was dropped from the queue in the meantime.
  @discardableResult
  private func update(_ signup: QueuedSignup) -> Bool {
    guard let index = signups.firstIndex(where: { $0.id == signup.id }) else { return false }
    signups[index] = signup
    persist()
    return true
  }

  private func persist() {
    storage.save(signups)
  }
}
