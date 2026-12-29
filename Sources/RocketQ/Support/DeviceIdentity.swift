import Foundation
import Security

/// Provides a random, per-device identifier that is stored in the Keychain.
///
/// Keychain items usually survive an app reinstall, so the identifier stays the same until the device is erased.
///
/// The identifier is used for deduplication and abuse resistance on the RocketQ backend. It is not derived from
/// any hardware or advertising identifier (no IDFA, no IDFV), so it never leaves the app's own Keychain scope.
struct DeviceIdentity: Sendable {
	/// The Keychain service name. Changing it makes every install look like a new device to the backend.
	static let defaultService = "app.rocketq.sdk"

	private static let account = "device-id"

	private let service: String
	private let cache = Locked<String?>(nil)

	#if os(macOS)
	/// The `UserDefaults` suite that holds the identifier when the data protection Keychain is unavailable (see `save`).
	/// `nil` means the app's standard defaults. A name is stored because `UserDefaults` is not `Sendable`.
	private let defaultsSuiteName: String?

	/// Creates an identity store for the given Keychain `service`.
	///
	/// `defaultsSuiteName` selects the `UserDefaults` fallback for macOS builds without a Keychain entitlement.
	init(service: String = DeviceIdentity.defaultService, defaultsSuiteName: String? = nil) {
		self.service = service
		self.defaultsSuiteName = defaultsSuiteName
	}

	private var defaults: UserDefaults {
		defaultsSuiteName.flatMap { UserDefaults(suiteName: $0) } ?? .standard
	}

	private var defaultsKey: String { "\(service).\(Self.account)" }
	#else
	/// Creates an identity store for the given Keychain `service`.
	init(service: String = DeviceIdentity.defaultService) {
		self.service = service
	}
	#endif

	/// Returns the stored identifier, generating and persisting a new one on first use.
	///
	/// The value is cached in memory so a Keychain that is temporarily unavailable (for example before first unlock)
	/// does not cause a different identifier to be reported on every call.
	func deviceID() -> String {
		cache.withLock { cached in
			if let cached {
				return cached
			}
			let resolved = load() ?? generateAndStore()
			cached = resolved
			return resolved
		}
	}

	private func generateAndStore() -> String {
		let newID = UUID().uuidString.lowercased()
		save(newID)
		return newID
	}

	/// Looks up the identifier, preferring the data protection Keychain.
	private func load() -> String? {
		if let value = read() {
			return value
		}
		#if os(macOS)
		if let value = defaults.string(forKey: defaultsKey) {
			// Move it into the Keychain once the app has a Keychain entitlement, so the identifier stays the same.
			if write(value) == errSecSuccess {
				defaults.removeObject(forKey: defaultsKey)
			}
			return value
		}
		#endif
		return nil
	}

	private func save(_ value: String) {
		let status = write(value)
		#if os(macOS)
		// Without a Keychain entitlement (for example unsigned, ad-hoc signed or development-signed builds without a
		// provisioning profile) the data protection Keychain refuses writes. Keep the identifier in `UserDefaults`.
		// The identifier is random and not secret, so the only cost is that it does not survive an app reinstall.
		if status == errSecMissingEntitlement {
			defaults.set(value, forKey: defaultsKey)
		}
		#endif
	}

	/// The attributes that identify the item.
	///
	/// On macOS this always targets the data protection Keychain. Never query the legacy file-based Keychain, not even
	/// to read: it shows a login password prompt for items created by a different code signature, and neither
	/// `LAContext` nor other data protection Keychain attributes suppress it.
	private func baseQuery() -> [String: Any] {
		var query: [String: Any] = [
			kSecClass as String: kSecClassGenericPassword,
			kSecAttrService as String: service,
			kSecAttrAccount as String: Self.account,
		]
		#if os(macOS)
		query[kSecUseDataProtectionKeychain as String] = true
		#endif
		return query
	}

	private func read() -> String? {
		var query = baseQuery()
		query[kSecReturnData as String] = true
		query[kSecMatchLimit as String] = kSecMatchLimitOne

		var item: CFTypeRef?
		let status = SecItemCopyMatching(query as CFDictionary, &item)
		guard status == errSecSuccess, let data = item as? Data else { return nil }
		return String(data: data, encoding: .utf8)
	}

	@discardableResult
	private func write(_ value: String) -> OSStatus {
		let data = Data(value.utf8)
		var attributes = baseQuery()
		attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
		attributes[kSecValueData as String] = data

		let addStatus = SecItemAdd(attributes as CFDictionary, nil)
		if addStatus == errSecDuplicateItem {
			return SecItemUpdate(
				baseQuery() as CFDictionary,
				[kSecValueData as String: data] as CFDictionary
			)
		}
		return addStatus
	}
}
