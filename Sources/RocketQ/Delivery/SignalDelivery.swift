import Foundation

/// Sends custom in-app signals to RocketQ.
///
/// Every signal is sent independently and immediately. Retryable failures are retried a few times with a short delay,
/// after which the signal is dropped. Signals are never persisted: they are lightweight events, and losing the odd one
/// when the app is terminated mid-delivery is an accepted trade-off.
struct SignalDelivery: Sendable {
	/// How many times a signal is attempted before it is dropped.
	static let maxAttempts = 3

	/// The longest the sender waits before a retry, in seconds, even when the server asks for more.
	static let maxRetryDelaySeconds: TimeInterval = 30

	private let apiClient: APIClient
	private let revenueCat: RevenueCatLink
	private let deviceIdentity: DeviceIdentity
	private let logger: RocketQLogger
	private let sleep: SleepFunction

	/// Creates a sender.
	init(
		apiClient: APIClient,
		revenueCat: RevenueCatLink,
		deviceIdentity: DeviceIdentity,
		logger: RocketQLogger,
		sleep: @escaping SleepFunction = SystemClock.sleep
	) {
		self.apiClient = apiClient
		self.revenueCat = revenueCat
		self.deviceIdentity = deviceIdentity
		self.logger = logger
		self.sleep = sleep
	}

	/// The delay before retrying after `attempt` failed attempts: 2s, 4s, …
	static func retryDelay(afterAttempts attempt: Int) -> TimeInterval {
		TimeInterval(2 * attempt)
	}

	/// Sends `signal`, retrying retryable failures up to ``maxAttempts`` times.
	func send(_ signal: OutgoingSignal) async {
		guard let appUserID = revenueCat.appUserID() else {
			logger.debug("Dropped signal \(signal.name): RevenueCat appUserID is unavailable")
			return
		}
		let deviceID = deviceIdentity.deviceID()

		for attempt in 1...Self.maxAttempts {
			let delay: TimeInterval
			switch await apiClient.submit(signal: signal, appUserID: appUserID, deviceID: deviceID) {
			case .accepted:
				return
			case .rejected(let message):
				logger.warning("Dropped signal \(signal.name) after client error: \(message)")
				return
			case .retryable(let serverDelay):
				delay = min(serverDelay ?? Self.retryDelay(afterAttempts: attempt), Self.maxRetryDelaySeconds)
			}

			guard attempt < Self.maxAttempts else { break }
			await sleep(delay)
		}
		logger.debug("Dropped signal \(signal.name) after \(Self.maxAttempts) failed attempts")
	}
}
