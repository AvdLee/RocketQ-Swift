import Foundation

/// The entry point of the RocketQ SDK.
///
/// RocketQ collects the email address a customer enters in your app, stores it on their RevenueCat profile, and
/// registers a double opt-in signup with RocketQ. Only confirmed addresses receive lifecycle email.
///
/// ```swift
/// // After Purchases.configure(...)
/// RocketQ.configure(
///   apiKey: "rq_pub_...",
///   revenueCat: RevenueCatLink(
///     appUserID: { Purchases.isConfigured ? Purchases.shared.appUserID : nil },
///     setEmail: { Purchases.shared.attribution.setEmail($0) }
///   )
/// )
///
/// // After the customer opts in on your sign-up form
/// RocketQ.shared.collect(email: email, consentText: "Email me about my account and trial")
/// ```
///
/// All methods are safe to call from any thread. They never throw and never block: work is queued, persisted where
/// needed, and retried in the background. Until ``configure(_:revenueCat:)`` has run with a valid key, every call is a
/// silent no-op.
public final class RocketQ: Sendable {
  /// The shared instance. Configure it with ``configure(apiKey:revenueCat:logLevel:)`` before use.
  public static let shared = RocketQ()

  /// How long a repeated submission of the same email address is ignored, in milliseconds.
  private static let cooldownWindowMs = 30_000

  /// Everything that exists only while the SDK is active.
  private struct Runtime: Sendable {
    let logger: RocketQLogger
    let revenueCat: any RevenueCatBridge
    let signupQueue: SignupQueue
    let signalQueue: SignalQueue
    let now: NowFunction
  }

  private struct State {
    /// `nil` while the SDK is unconfigured, disabled, or configured with an invalid key.
    var runtime: Runtime?
    /// Normalized email address → time of the last accepted submission, used to deduplicate rapid resubmits.
    var recentSubmissions: [String: Int] = [:]
  }

  private let state = Locked(State())

  private init() {}

  // MARK: - Configuration

  /// Configures the SDK with an API key and starts observing the app lifecycle.
  ///
  /// Call this once at launch, after RevenueCat has been configured.
  ///
  /// - Parameters:
  ///   - apiKey: Your RocketQ public API key, starting with `rq_pub_`. An invalid key disables the SDK.
  ///   - revenueCat: The link that lets RocketQ read the App User ID and store the email on the customer.
  ///   - logLevel: The logging verbosity. Defaults to ``LogLevel/warning``.
  public static func configure(apiKey: String, revenueCat: RevenueCatLink, logLevel: LogLevel = .warning) {
    configure(Configuration(apiKey: apiKey, logLevel: logLevel), revenueCat: revenueCat)
  }

  /// Configures the SDK with a full ``Configuration`` and starts observing the app lifecycle.
  ///
  /// Call this once at launch, after RevenueCat has been configured. Calling it again replaces the previous setup.
  ///
  /// - Parameters:
  ///   - configuration: The SDK settings.
  ///   - revenueCat: The link that lets RocketQ read the App User ID and store the email on the customer.
  public static func configure(_ configuration: Configuration, revenueCat: RevenueCatLink) {
    shared.apply(configuration, revenueCat: ClosureRevenueCatBridge(link: revenueCat))
  }

  // MARK: - Public API

  /// Collects an email address for double opt-in lifecycle email.
  ///
  /// The address is normalized, validated, stored on the RevenueCat customer, and queued for delivery to RocketQ.
  /// Invalid addresses and repeated submissions of the same address within 30 seconds are ignored.
  ///
  /// Only call this after the customer explicitly opted in, and never require an email to use your app.
  ///
  /// - Parameters:
  ///   - email: The address the customer entered. Surrounding whitespace and letter case are normalized.
  ///   - consentText: The consent copy the customer agreed to, for example "Email me about my account and trial".
  public func collect(email: String, consentText: String? = nil) {
    guard let runtime = currentRuntime() else { return }

    let normalized = EmailValidator.normalized(email)
    guard EmailValidator.isValid(normalized) else {
      runtime.logger.warning("Dropped invalid email")
      return
    }
    guard runtime.revenueCat.isConfigured else {
      runtime.logger.error(
        "collect called before RevenueCat was configured; skipping signup. Configure RevenueCat first.")
      return
    }
    guard registerSubmission(of: normalized, at: runtime.now()) else {
      runtime.logger.debug("Ignored duplicate email within cooldown window")
      return
    }

    runtime.revenueCat.setEmail(normalized)
    Task {
      await runtime.signupQueue.enqueue(email: normalized, consentText: consentText)
    }
  }

  /// Records an in-app event for timing experiments and lifecycle triggers.
  ///
  /// Signals never send email. They are queued in memory and retried, and the oldest are dropped when too many pile up.
  ///
  /// - Parameters:
  ///   - name: The signal name, for example `first_compress_complete`. Empty names are ignored.
  ///   - properties: Optional string properties attached to the signal.
  public func signal(_ name: String, properties: [String: String]? = nil) {
    guard let runtime = currentRuntime() else { return }
    guard runtime.revenueCat.isConfigured else {
      runtime.logger.error("signal called before RevenueCat was configured; skipping.")
      return
    }

    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else {
      runtime.logger.warning("Dropped empty signal name")
      return
    }

    Task {
      await runtime.signalQueue.enqueue(name: trimmed, properties: properties)
    }
  }

  // MARK: - Internal (tests)

  /// Configures the SDK with injectable dependencies. The public `configure` methods call this with production defaults.
  ///
  /// - Parameters:
  ///   - configuration: The SDK settings.
  ///   - revenueCat: The RevenueCat abstraction.
  ///   - storageDirectory: Where pending signups are persisted. Defaults to `Application Support/RocketQ`.
  ///   - session: The `URLSession` used for requests. Defaults to `URLSession.shared`.
  ///   - sleep: The function used to wait between retries. Defaults to `Task.sleep`.
  ///   - now: The clock. Defaults to the system clock.
  func apply(
    _ configuration: Configuration,
    revenueCat: any RevenueCatBridge,
    storageDirectory: URL? = nil,
    session: URLSession? = nil,
    sleep: SleepFunction? = nil,
    now: NowFunction? = nil
  ) {
    let logger = RocketQLogger(level: configuration.logLevel)

    guard configuration.apiKey.hasPrefix(Configuration.publicKeyPrefix) else {
      logger.error("Invalid RocketQ API key; expected prefix \(Configuration.publicKeyPrefix). SDK is disabled.")
      deactivate()
      return
    }
    guard configuration.isEnabled else {
      deactivate()
      return
    }

    let sleep = sleep ?? SystemClock.sleep
    let now = now ?? SystemClock.nowMilliseconds
    let deviceIdentity = DeviceIdentity()
    let apiClient = APIClient(
      apiKey: configuration.apiKey,
      endpoint: configuration.endpoint,
      logger: logger,
      session: session ?? .shared
    )
    let signupQueue = SignupQueue(
      storage: SignupQueueStorage(directoryURL: storageDirectory ?? Self.defaultStorageDirectory, logger: logger),
      apiClient: apiClient,
      revenueCat: revenueCat,
      deviceIdentity: deviceIdentity,
      logger: logger,
      sleep: sleep,
      now: now
    )
    let signalQueue = SignalQueue(
      apiClient: apiClient,
      revenueCat: revenueCat,
      deviceIdentity: deviceIdentity,
      logger: logger,
      sleep: sleep,
      now: now
    )

    state.withLock {
      $0.runtime = Runtime(
        logger: logger,
        revenueCat: revenueCat,
        signupQueue: signupQueue,
        signalQueue: signalQueue,
        now: now
      )
    }

    Task {
      await signupQueue.startLifecycleObservation()
      await signupQueue.flush()
    }
  }

  /// Returns the SDK to its unconfigured state. Only intended for tests.
  func resetForTesting() {
    state.withLock { $0 = State() }
  }

  // MARK: - Private

  private static var defaultStorageDirectory: URL {
    let base =
      FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
      ?? FileManager.default.temporaryDirectory
    return base.appendingPathComponent("RocketQ", isDirectory: true)
  }

  private func currentRuntime() -> Runtime? {
    state.withLock { $0.runtime }
  }

  private func deactivate() {
    state.withLock { $0.runtime = nil }
  }

  /// Records `email` as submitted at `current` and returns `true`, or returns `false` when it was submitted recently.
  private func registerSubmission(of email: String, at current: Int) -> Bool {
    state.withLock { state in
      state.recentSubmissions = state.recentSubmissions.filter { current - $0.value < Self.cooldownWindowMs }
      guard state.recentSubmissions[email] == nil else { return false }
      state.recentSubmissions[email] = current
      return true
    }
  }
}
