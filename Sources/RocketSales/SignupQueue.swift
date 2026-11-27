import Foundation
import Network
#if canImport(UIKit)
  import UIKit
#endif

typealias SleepFunction = @Sendable (TimeInterval) async -> Void

let defaultSleep: SleepFunction = { seconds in
  try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
}

actor SignupQueue {
  static let maxQueued = 50
  static let maxSessionFailures = 6

  private var signups: [QueuedSignup] = []
  private let storage: SignupQueueStorage
  private let apiClient: APIClient
  private let revenueCat: any RevenueCatBridge
  private let deviceIdentity: DeviceIdentity
  private let logger: Logger
  private let sleep: SleepFunction
  private let now: @Sendable () -> Int
  private var isFlushing = false
  private var pendingFlushContinuations: [CheckedContinuation<Void, Never>] = []
  private var pathMonitor: NWPathMonitor?
  nonisolated(unsafe) private var didBecomeActiveToken: NSObjectProtocol?
  nonisolated(unsafe) private var didEnterBackgroundToken: NSObjectProtocol?

  init(
    storage: SignupQueueStorage,
    apiClient: APIClient,
    revenueCat: any RevenueCatBridge,
    deviceIdentity: DeviceIdentity,
    logger: Logger,
    sleep: @escaping SleepFunction = defaultSleep,
    now: @escaping @Sendable () -> Int = { Int(Date().timeIntervalSince1970 * 1000) }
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

  deinit {
    pathMonitor?.cancel()
    #if canImport(UIKit)
      if let didBecomeActiveToken {
        NotificationCenter.default.removeObserver(didBecomeActiveToken)
      }
      if let didEnterBackgroundToken {
        NotificationCenter.default.removeObserver(didEnterBackgroundToken)
      }
    #endif
  }

  func startLifecycleObservation() {
    startNetworkMonitor()
    #if canImport(UIKit)
      didBecomeActiveToken = NotificationCenter.default.addObserver(
        forName: UIApplication.didBecomeActiveNotification,
        object: nil,
        queue: nil
      ) { [weak self] _ in
        guard let self else { return }
        Task { await self.flush() }
      }
      didEnterBackgroundToken = NotificationCenter.default.addObserver(
        forName: UIApplication.didEnterBackgroundNotification,
        object: nil,
        queue: nil
      ) { [weak self] _ in
        guard let self else { return }
        Task { await self.flush() }
      }
    #endif
  }

  func enqueue(email: String, consentText: String?) {
    let signup = QueuedSignup(
      email: email,
      consentText: consentText,
      collectedAtMs: now()
    )
    signups.append(signup)
    if signups.count > Self.maxQueued {
      let overflow = signups.count - Self.maxQueued
      signups.removeFirst(overflow)
      logger.warning("Signup queue full; dropped \(overflow) oldest entries")
    }
    persist()
    Task { await flush() }
  }

  func pendingCount() -> Int {
    signups.count
  }

  func pendingSignups() -> [QueuedSignup] {
    signups
  }

  func flush() async {
    if isFlushing {
      await withCheckedContinuation { continuation in
        pendingFlushContinuations.append(continuation)
      }
      await flush()
      return
    }
    isFlushing = true
    defer {
      isFlushing = false
      let waiters = pendingFlushContinuations
      pendingFlushContinuations.removeAll()
      for waiter in waiters {
        waiter.resume()
      }
    }

    for index in signups.indices where signups[index].sessionFailureCount >= Self.maxSessionFailures {
      signups[index].sessionFailureCount = 0
      signups[index].nextRetryAtMs = nil
    }

    guard !signups.isEmpty else { return }

    var index = 0
    while index < signups.count {
      var signup = signups[index]
      let currentMs = now()
      if let retryAt = signup.nextRetryAtMs, retryAt > currentMs {
        index += 1
        continue
      }

      guard let appUserID = revenueCat.appUserID else {
        logger.error("Skipping signup flush: RevenueCat appUserID is unavailable")
        index += 1
        continue
      }

      let deviceID = deviceIdentity.deviceID()
      let result = await apiClient.submit(signup: signup, appUserID: appUserID, deviceID: deviceID)

      switch result {
      case .accepted:
        signups.remove(at: index)
        persist()
      case .clientError(let message):
        logger.error("Signup rejected: \(message)")
        signups.remove(at: index)
        persist()
      case .rateLimited(let seconds):
        signup.nextRetryAtMs = currentMs + (seconds * 1000)
        signups[index] = signup
        persist()
        index += 1
      case .serverError, .networkError:
        signup.sessionFailureCount += 1
        if signup.sessionFailureCount >= Self.maxSessionFailures {
          signups[index] = signup
          persist()
          index += 1
          continue
        }
        let delaySeconds = min(pow(2.0, Double(signup.sessionFailureCount - 1)), 60.0)
        signups[index] = signup
        persist()
        await sleep(delaySeconds)
      }
    }
  }

  private func persist() {
    storage.save(signups)
  }

  private func startNetworkMonitor() {
    let monitor = NWPathMonitor()
    monitor.pathUpdateHandler = { [weak self] path in
      guard path.status == .satisfied, let self else { return }
      Task { await self.flush() }
    }
    monitor.start(queue: DispatchQueue(label: "com.rockettools.RocketSales.network"))
    pathMonitor = monitor
  }
}