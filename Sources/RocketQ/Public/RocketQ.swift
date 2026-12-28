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
/// // The line your sign-up form shows under the email field
/// let consentText = String(localized: "Email me about my account and trial")
///
/// // After the customer opts in
/// RocketQ.shared.collect(email: email, consentText: consentText, source: "onboarding")
/// ```
///
/// All methods are safe to call from any thread. They never throw and never block: work happens in the background.
/// An email that could not be delivered is kept on disk and retried. Until ``configure(_:revenueCat:)`` has run with a
/// valid key, every call is a silent no-op.
public final class RocketQ: Sendable {
	/// The shared instance. Configure it with ``configure(apiKey:revenueCat:logLevel:)`` before use.
	public static let shared = RocketQ()

	/// The RocketQ API.
	static let defaultEndpoint = URL(string: "https://dash.rocketq.app")!

	/// The prefix every RocketQ public API key starts with. Keys with another prefix disable the SDK.
	private static let publicKeyPrefix = "rq_pub_"

	/// How long a repeated submission of the same email address is ignored, in milliseconds.
	private static let cooldownWindowMs = 30_000

	/// Everything that exists only while the SDK is active.
	private struct Runtime: Sendable {
		let logger: RocketQLogger
		let revenueCat: RevenueCatLink
		let signupDelivery: SignupDelivery
		let signalDelivery: SignalDelivery
		let now: NowFunction
	}

	private struct State {
		/// `nil` while the SDK is unconfigured, disabled, or configured with an invalid key.
		var runtime: Runtime?
		/// The most recent email passed to `collect`, used to ignore rapid resubmits of the same address.
		var lastSubmission: Submission?
	}

	private struct Submission {
		let email: String
		let timeMs: Int
	}

	private let state = Locked(State())

	private init() {}

	// MARK: - Setup

	/// Configures the SDK and retries an email that is still waiting to be delivered.
	///
	/// Call this once at launch, after RevenueCat has been configured. Calling it again replaces the previous setup.
	///
	/// - Parameters:
	///   - apiKey: Your RocketQ public API key, starting with `rq_pub_`. An invalid key disables the SDK.
	///   - revenueCat: The link that lets RocketQ read the App User ID and store the email on the customer.
	///   - logLevel: The logging verbosity. Defaults to ``LogLevel/warning``.
	public static func configure(apiKey: String, revenueCat: RevenueCatLink, logLevel: LogLevel = .warning) {
		shared.apply(apiKey: apiKey, logLevel: logLevel, revenueCat: revenueCat)
	}

	// MARK: - Public API

	/// Collects an email address for double opt-in lifecycle email.
	///
	/// The address is normalized, validated, stored on the RevenueCat customer, and sent to RocketQ. If delivery fails,
	/// the address is kept on disk and retried at the next launch or `collect` call. The SDK keeps a single
	/// signup: a newer address replaces one that has not been delivered yet.
	///
	/// Invalid addresses and repeated submissions of the same address within 30 seconds are ignored.
	///
	/// Only call this after the customer explicitly opted in, and never require an email to use your app.
	///
	/// - Parameters:
	///   - email: The address the customer entered. Surrounding whitespace and letter case are normalized.
	///   - consentText: The consent line your form showed, for example "Email me about my account and trial". RocketQ
	///     keeps it as your proof of what the customer agreed to, so pass the same string you show, in their language.
	///   - source: Where in your app you asked, for example `onboarding`, `settings` or `paywall`, so you can see
	///     which screens collect addresses. Use a fixed name of at most 40 letters, numbers, `_`, `-`, `.` or `:`.
	///     Anything else is left out. Never put personal data in it.
	public func collect(email: String, consentText: String? = nil, source: String? = nil) {
		guard let runtime = currentRuntime() else { return }

		let normalized = EmailValidator.normalized(email)
		guard EmailValidator.isValid(normalized) else {
			runtime.logger.warning("Dropped invalid email")
			return
		}
		guard runtime.revenueCat.appUserID() != nil else {
			runtime.logger.error(
				"collect called before RevenueCat was configured; skipping signup. Configure RevenueCat first.")
			return
		}
		guard registerSubmission(of: normalized, at: runtime.now()) else {
			runtime.logger.debug("Ignored duplicate email within cooldown window")
			return
		}

		runtime.revenueCat.setEmail(normalized)
		let cleanedSource = source.flatMap(SignupSource.cleaned)
		if source != nil, cleanedSource == nil {
			runtime.logger.warning("Left out the source: use at most 40 letters, numbers, _ - . or :")
		}
		let signup = PendingSignup(
			email: normalized,
			consentText: consentText,
			collectedAtMs: runtime.now(),
			source: cleanedSource,
			appVersion: ClientMetadata.appVersion
		)
		Task {
			await runtime.signupDelivery.submit(signup)
		}
	}

	/// Records an in-app event for timing experiments and lifecycle triggers.
	///
	/// Signals never send email on their own. They are sent immediately and retried a few times on failure. They are not
	/// persisted, so a signal still being retried when the app is terminated is lost.
	///
	/// - Parameters:
	///   - name: The signal name, for example `first_compress_complete`. Empty names are ignored.
	///   - properties: Optional string properties attached to the signal. Never include personal data such as email
	///     addresses or names.
	public func signal(_ name: String, properties: [String: String]? = nil) {
		guard let runtime = currentRuntime() else { return }
		guard runtime.revenueCat.appUserID() != nil else {
			runtime.logger.error("signal called before RevenueCat was configured; skipping.")
			return
		}

		let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !trimmed.isEmpty else {
			runtime.logger.warning("Dropped empty signal name")
			return
		}

		let signal = OutgoingSignal(name: trimmed, properties: properties, occurredAtMs: runtime.now())
		Task {
			await runtime.signalDelivery.send(signal)
		}
	}

	// MARK: - Internal (tests)

	/// Configures the SDK with injectable dependencies. The public `configure` methods call this with production defaults.
	///
	/// - Parameters:
	///   - apiKey: The RocketQ public API key.
	///   - logLevel: The logging verbosity.
	///   - revenueCat: The link to RevenueCat.
	///   - endpoint: The base URL of the RocketQ API. Tests point it at a stub.
	///   - storageDirectory: Where pending signups are persisted. Defaults to `Application Support/RocketQ`.
	///   - session: The `URLSession` used for requests. Defaults to `URLSession.shared`.
	///   - sleep: The function used to wait between signal retries. Defaults to `Task.sleep`.
	///   - now: The clock. Defaults to the system clock.
	func apply(
		apiKey: String,
		logLevel: LogLevel,
		revenueCat: RevenueCatLink,
		endpoint: URL = RocketQ.defaultEndpoint,
		storageDirectory: URL? = nil,
		session: URLSession? = nil,
		sleep: SleepFunction? = nil,
		now: NowFunction? = nil
	) {
		let logger = RocketQLogger(level: logLevel)

		guard apiKey.hasPrefix(Self.publicKeyPrefix) else {
			logger.error("Invalid RocketQ API key; expected prefix \(Self.publicKeyPrefix). SDK is disabled.")
			deactivate()
			return
		}

		let sleep = sleep ?? SystemClock.sleep
		let now = now ?? SystemClock.nowMilliseconds
		let deviceIdentity = DeviceIdentity()
		let apiClient = APIClient(
			apiKey: apiKey,
			endpoint: endpoint,
			logger: logger,
			session: session ?? .shared
		)
		let signupDelivery = SignupDelivery(
			store: PendingSignupStore(directoryURL: storageDirectory ?? Self.defaultStorageDirectory, logger: logger),
			apiClient: apiClient,
			revenueCat: revenueCat,
			deviceIdentity: deviceIdentity,
			logger: logger
		)
		let signalDelivery = SignalDelivery(
			apiClient: apiClient,
			revenueCat: revenueCat,
			deviceIdentity: deviceIdentity,
			logger: logger,
			sleep: sleep
		)

		state.withLock {
			$0.runtime = Runtime(
				logger: logger,
				revenueCat: revenueCat,
				signupDelivery: signupDelivery,
				signalDelivery: signalDelivery,
				now: now
			)
		}

		Task {
			await signupDelivery.deliverPending()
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
			if let last = state.lastSubmission, last.email == email, current - last.timeMs < Self.cooldownWindowMs {
				return false
			}
			state.lastSubmission = Submission(email: email, timeMs: current)
			return true
		}
	}
}
