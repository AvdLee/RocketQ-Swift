import Foundation
import Network
#if canImport(UIKit)
  import UIKit
#endif
#if canImport(AppKit)
  import AppKit
#endif

actor SignalQueue {
  static let maxQueued = 200

  private var signals: [QueuedSignal] = []
  private let apiClient: APIClient
  private let revenueCat: any RevenueCatBridge
  private let deviceIdentity: DeviceIdentity
  private let logger: Logger
  private let sleep: SleepFunction
  private let now: @Sendable () -> Int
  private var isFlushing = false
  private let trackAppLifecycle: Bool
  nonisolated(unsafe) private var didBecomeActiveToken: NSObjectProtocol?
  nonisolated(unsafe) private var didEnterBackgroundToken: NSObjectProtocol?

  init(
    apiClient: APIClient,
    revenueCat: any RevenueCatBridge,
    deviceIdentity: DeviceIdentity,
    logger: Logger,
    trackAppLifecycle: Bool = true,
    sleep: @escaping SleepFunction = defaultSleep,
    now: @escaping @Sendable () -> Int = { Int(Date().timeIntervalSince1970 * 1000) }
  ) {
    self.apiClient = apiClient
    self.revenueCat = revenueCat
    self.deviceIdentity = deviceIdentity
    self.logger = logger
    self.trackAppLifecycle = trackAppLifecycle
    self.sleep = sleep
    self.now = now
  }

  deinit {
    #if canImport(UIKit)
      if let didBecomeActiveToken {
        NotificationCenter.default.removeObserver(didBecomeActiveToken)
      }
      if let didEnterBackgroundToken {
        NotificationCenter.default.removeObserver(didEnterBackgroundToken)
      }
    #elseif canImport(AppKit)
      if let didBecomeActiveToken {
        NotificationCenter.default.removeObserver(didBecomeActiveToken)
      }
      if let didEnterBackgroundToken {
        NotificationCenter.default.removeObserver(didEnterBackgroundToken)
      }
    #endif
  }

  func startLifecycleObservation() {
    guard trackAppLifecycle else { return }
    #if canImport(UIKit)
      didBecomeActiveToken = NotificationCenter.default.addObserver(
        forName: UIApplication.didBecomeActiveNotification,
        object: nil,
        queue: nil
      ) { [weak self] _ in
        guard let self else { return }
        Task { await self.enqueueLifecycle(name: StandardSignals.didBecomeActive) }
      }
      didEnterBackgroundToken = NotificationCenter.default.addObserver(
        forName: UIApplication.didEnterBackgroundNotification,
        object: nil,
        queue: nil
      ) { [weak self] _ in
        guard let self else { return }
        Task { await self.enqueueLifecycle(name: StandardSignals.didEnterBackground) }
      }
    #elseif canImport(AppKit)
      didBecomeActiveToken = NotificationCenter.default.addObserver(
        forName: NSApplication.didBecomeActiveNotification,
        object: nil,
        queue: nil
      ) { [weak self] _ in
        guard let self else { return }
        Task { await self.enqueueLifecycle(name: StandardSignals.didBecomeActive) }
      }
      didEnterBackgroundToken = NotificationCenter.default.addObserver(
        forName: NSApplication.didResignActiveNotification,
        object: nil,
        queue: nil
      ) { [weak self] _ in
        guard let self else { return }
        Task { await self.enqueueLifecycle(name: StandardSignals.didEnterBackground) }
      }
    #endif
  }

  /// Used by lifecycle observers and by tests.
  func enqueueLifecycle(name: String) {
    enqueue(name: name, properties: nil)
  }

  func enqueue(name: String, properties: [String: String]?) {
    let signal = QueuedSignal(name: name, properties: properties, occurredAtMs: now())
    if signals.count >= Self.maxQueued {
      signals.removeFirst()
    }
    signals.append(signal)
    Task { await flush() }
  }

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
      let result = await apiClient.submit(signal: signal, appUserID: appUserID, deviceID: deviceID)
      switch result {
      case .accepted:
        signals.removeFirst()
      case .rateLimited(let seconds):
        logger.debug("Signal rate limited; retry in \(seconds)s")
        await sleep(TimeInterval(seconds))
        return
      case .clientError(let message):
        logger.warning("Dropped signal after client error: \(message)")
        signals.removeFirst()
      case .serverError, .networkError:
        logger.debug("Signal flush paused after transport error")
        return
      }
    }
  }
}