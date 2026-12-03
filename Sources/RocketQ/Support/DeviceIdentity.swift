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

	/// Creates an identity store for the given Keychain `service`.
	init(service: String = DeviceIdentity.defaultService) {
		self.service = service
	}

	/// Returns the stored identifier, generating and persisting a new one on first use.
	///
	/// The value is cached in memory so a Keychain that is temporarily unavailable (for example before first unlock)
	/// does not cause a different identifier to be reported on every call.
	func deviceID() -> String {
		cache.withLock { cached in
			if let cached {
				return cached
			}
			let resolved = loadKeychain() ?? generateAndStore()
			cached = resolved
			return resolved
		}
	}

	private func generateAndStore() -> String {
		let newID = UUID().uuidString.lowercased()
		saveKeychain(newID)
		return newID
	}

	private var baseQuery: [String: Any] {
		[
			kSecClass as String: kSecClassGenericPassword,
			kSecAttrService as String: service,
			kSecAttrAccount as String: Self.account,
		]
	}

	private func loadKeychain() -> String? {
		var query = baseQuery
		query[kSecReturnData as String] = true
		query[kSecMatchLimit as String] = kSecMatchLimitOne

		var item: CFTypeRef?
		let status = SecItemCopyMatching(query as CFDictionary, &item)
		guard status == errSecSuccess, let data = item as? Data else { return nil }
		return String(data: data, encoding: .utf8)
	}

	private func saveKeychain(_ value: String) {
		let data = Data(value.utf8)
		var attributes = baseQuery
		attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
		attributes[kSecValueData as String] = data

		let addStatus = SecItemAdd(attributes as CFDictionary, nil)
		if addStatus == errSecDuplicateItem {
			SecItemUpdate(baseQuery as CFDictionary, [kSecValueData as String: data] as CFDictionary)
		}
	}
}
