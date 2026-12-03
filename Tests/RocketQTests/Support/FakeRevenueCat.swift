import Foundation

@testable import RocketQ

/// A RevenueCat stand-in that records the emails it was asked to store.
final class FakeRevenueCat: Sendable {
	private struct State {
		var appUserID: String?
		var emails: [String] = []
	}

	private let state: Locked<State>

	/// Pass `nil` to simulate RevenueCat not being configured yet.
	init(appUserID: String? = "rc_user_123") {
		state = Locked(State(appUserID: appUserID))
	}

	var appUserID: String? {
		get { state.withLock { $0.appUserID } }
		set { state.withLock { $0.appUserID = newValue } }
	}

	var emails: [String] { state.withLock { $0.emails } }

	/// The link the SDK under test talks to.
	var link: RevenueCatLink {
		RevenueCatLink(
			appUserID: { [self] in appUserID },
			setEmail: { [self] email in state.withLock { $0.emails.append(email) } }
		)
	}
}
