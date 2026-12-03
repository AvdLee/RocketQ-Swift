import Foundation

/// Delivers the customer's email signup to RocketQ.
///
/// The SDK keeps **one** signup: the most recent email. A newer email replaces an undelivered older one, which matches
/// how the address is stored on the RevenueCat customer, where the latest value also wins.
///
/// The signup is written to disk before the first attempt and removed once RocketQ accepted or permanently rejected it.
/// A failed attempt (offline, rate limited, server error) leaves it in place. There are no timers: delivery is retried
/// the next time the SDK is configured (every app launch) and whenever another email is collected.
actor SignupDelivery {
	private var pending: PendingSignup?
	private var isDelivering = false

	private let store: PendingSignupStore
	private let apiClient: APIClient
	private let revenueCat: RevenueCatLink
	private let deviceIdentity: DeviceIdentity
	private let logger: RocketQLogger

	/// Creates the delivery and loads a signup left over from a previous session.
	init(
		store: PendingSignupStore,
		apiClient: APIClient,
		revenueCat: RevenueCatLink,
		deviceIdentity: DeviceIdentity,
		logger: RocketQLogger
	) {
		self.store = store
		self.apiClient = apiClient
		self.revenueCat = revenueCat
		self.deviceIdentity = deviceIdentity
		self.logger = logger
		self.pending = store.load()
	}

	/// The signup that has not been delivered yet, if any.
	var pendingSignup: PendingSignup? {
		pending
	}

	/// Makes `signup` the pending signup, replacing any undelivered one, and attempts delivery.
	func submit(_ signup: PendingSignup) async {
		pending = signup
		store.save(signup)
		await deliverPending()
	}

	/// Attempts to deliver the pending signup. Does nothing when there is none or a delivery is already running.
	func deliverPending() async {
		guard !isDelivering else { return }
		isDelivering = true
		defer { isDelivering = false }

		while let signup = pending {
			guard let appUserID = revenueCat.appUserID() else {
				logger.error("Skipping signup delivery: RevenueCat appUserID is unavailable")
				return
			}

			switch await apiClient.submit(signup: signup, appUserID: appUserID, deviceID: deviceIdentity.deviceID()) {
			case .accepted:
				clear(signup)
			case .rejected(let message):
				// The backend rejected the signup for good, so retrying cannot help.
				logger.error("Signup rejected: \(message)")
				clear(signup)
			case .retryable:
				logger.debug("Signup delivery failed; it stays pending until the next trigger")
				// A newer email may have replaced this one while the request was in flight. Deliver that one now.
				if pending?.id == signup.id { return }
			}
		}
	}

	/// Clears `signup` unless a newer email replaced it while its request was in flight.
	private func clear(_ signup: PendingSignup) {
		guard pending?.id == signup.id else { return }
		pending = nil
		store.clear()
	}
}
