import Foundation

public final class RocketSales: @unchecked Sendable {
  public static let shared = RocketSales()

  private let lock = NSLock()
  private var isActive = false
  private var logger = Logger(level: .none)
  private var revenueCat: any RevenueCatBridge = UnconfiguredRevenueCatBridge()
  private var queue: SignupQueue?
  private var signalQueue: SignalQueue?
  private var recentSubmissions: [String: Int] = [:]
  private let cooldownWindowMs = 30_000
  private var now: @Sendable () -> Int = { Int(Date().timeIntervalSince1970 * 1000) }

  private init() {}

  internal func resetForTesting() {
    lock.lock()
    isActive = false
    queue = nil
    signalQueue = nil
    recentSubmissions = [:]
    logger = Logger(level: .none)
    revenueCat = UnconfiguredRevenueCatBridge()
    lock.unlock()
  }

  public static func configure(apiKey: String, revenueCat: RevenueCatLink, logLevel: LogLevel = .warning) {
    configure(Configuration(apiKey: apiKey, logLevel: logLevel), revenueCat: revenueCat)
  }

  public static func configure(_ configuration: Configuration, revenueCat: RevenueCatLink) {
    shared.apply(
      configuration,
      revenueCat: ClosureRevenueCatBridge(link: revenueCat),
      storageDirectory: nil,
      session: nil,
      sleep: nil,
      now: nil
    )
  }

  public func collect(email: String, consentText: String? = nil) {
    let normalized = EmailValidator.normalized(email)

    lock.lock()
    let active = isActive
    let log = logger
    let signupQueue = queue
    let purchases = revenueCat
    let clock = now
    lock.unlock()

    guard active, let signupQueue else { return }

    guard EmailValidator.isValid(normalized) else {
      log.warning("Dropped invalid email")
      return
    }

    lock.lock()
    let last = recentSubmissions[normalized]
    let current = clock()
    if let last, current - last < cooldownWindowMs {
      lock.unlock()
      log.debug("Ignored duplicate email within cooldown window")
      return
    }
    recentSubmissions[normalized] = current
    lock.unlock()

    guard purchases.isConfigured else {
      log.error("collect called before RevenueCat was configured; skipping signup. Configure RevenueCat first.")
      return
    }

    purchases.setEmail(normalized)
    Task {
      await signupQueue.enqueue(email: normalized, consentText: consentText)
    }
  }

  /// Records an in-app event for timing experiments and lifecycle triggers.
  public func signal(_ name: String, properties: [String: String]? = nil) {
    lock.lock()
    let active = isActive
    let log = logger
    let signals = signalQueue
    let purchases = revenueCat
    lock.unlock()

    guard active, let signals else { return }
    guard purchases.isConfigured else {
      log.error("signal called before RevenueCat was configured; skipping.")
      return
    }

    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else {
      log.warning("Dropped empty signal name")
      return
    }

    Task {
      await signals.enqueue(name: trimmed, properties: properties)
    }
  }

  // MARK: - Internal configuration (tests)

  internal func apply(
    _ configuration: Configuration,
    revenueCat: any RevenueCatBridge,
    storageDirectory: URL?,
    session: URLSession?,
    sleep: SleepFunction?,
    now: (@Sendable () -> Int)? = nil
  ) {
    if let now {
      self.now = now
    }
    let logger = Logger(level: configuration.logLevel)

    guard configuration.apiKey.hasPrefix("rs_pub_") else {
      logger.error("Invalid RocketSales API key; expected prefix rs_pub_. SDK is disabled.")
      lock.lock()
      isActive = false
      queue = nil
      signalQueue = nil
      self.logger = logger
      lock.unlock()
      return
    }

    guard configuration.isEnabled else {
      lock.lock()
      isActive = false
      queue = nil
      signalQueue = nil
      self.logger = logger
      lock.unlock()
      return
    }

    let directory =
      storageDirectory
      ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        .appendingPathComponent("RocketSales", isDirectory: true)

    let urlSession = session ?? .shared
    let apiClient = APIClient(
      apiKey: configuration.apiKey,
      endpoint: configuration.endpoint,
      logger: logger,
      session: urlSession
    )
    let storage = SignupQueueStorage(directoryURL: directory)
    let device = DeviceIdentity()
    let queue = SignupQueue(
      storage: storage,
      apiClient: apiClient,
      revenueCat: revenueCat,
      deviceIdentity: device,
      logger: logger,
      sleep: sleep ?? defaultSleep,
      now: self.now
    )
    let signalQueue = SignalQueue(
      apiClient: apiClient,
      revenueCat: revenueCat,
      deviceIdentity: device,
      logger: logger,
      trackAppLifecycle: configuration.trackAppLifecycle,
      sleep: sleep ?? defaultSleep,
      now: self.now
    )

    lock.lock()
    self.logger = logger
    self.revenueCat = revenueCat
    self.queue = queue
    self.signalQueue = signalQueue
    self.isActive = true
    lock.unlock()

    Task {
      await queue.startLifecycleObservation()
      await signalQueue.startLifecycleObservation()
      await queue.flush()
    }
  }
}