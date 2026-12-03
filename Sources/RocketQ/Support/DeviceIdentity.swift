import Foundation
import Security

#if os(macOS)
import LocalAuthentication
#endif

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
		if let value = read(legacy: false) {
			return value
		}
		#if os(macOS)
		// Installs from before the move to the data protection Keychain still have the item in the legacy
		// file-based Keychain. Carry the identifier over so the backend keeps seeing the same device.
		if let value = read(legacy: true) {
			write(value, legacy: false)
			return value
		}
		#endif
		return nil
	}

	private func save(_ value: String) {
		let status = write(value, legacy: false)
		#if os(macOS)
		// Without a Keychain entitlement (for example unsigned or ad-hoc signed builds) the data protection
		// Keychain refuses writes, so fall back to the legacy Keychain rather than losing the identifier.
		if status == errSecMissingEntitlement {
			write(value, legacy: true)
		}
		#endif
	}

	/// The attributes that identify the item.
	///
	/// On macOS the legacy file-based Keychain asks the user for their login password when an app with a different
	/// code signature touches an item. The data protection Keychain has no such prompt, so it is the default.
	/// `legacy` selects the file-based Keychain, and only exists on macOS.
	private func baseQuery(legacy: Bool) -> [String: Any] {
		var query: [String: Any] = [
			kSecClass as String: kSecClassGenericPassword,
			kSecAttrService as String: service,
			kSecAttrAccount as String: Self.account,
		]
		#if os(macOS)
		if legacy {
			// Never show a password prompt for the legacy Keychain: fail and let the caller carry on instead.
			let context = LAContext()
			context.interactionNotAllowed = true
			query[kSecUseAuthenticationContext as String] = context
		} else {
			query[kSecUseDataProtectionKeychain as String] = true
		}
		#endif
		return query
	}

	private func read(legacy: Bool) -> String? {
		var query = baseQuery(legacy: legacy)
		query[kSecReturnData as String] = true
		query[kSecMatchLimit as String] = kSecMatchLimitOne

		var item: CFTypeRef?
		let status = SecItemCopyMatching(query as CFDictionary, &item)
		guard status == errSecSuccess, let data = item as? Data else { return nil }
		return String(data: data, encoding: .utf8)
	}

	@discardableResult
	private func write(_ value: String, legacy: Bool) -> OSStatus {
		let data = Data(value.utf8)
		var attributes = baseQuery(legacy: legacy)
		attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
		attributes[kSecValueData as String] = data

		let addStatus = SecItemAdd(attributes as CFDictionary, nil)
		if addStatus == errSecDuplicateItem {
			return SecItemUpdate(
				baseQuery(legacy: legacy) as CFDictionary,
				[kSecValueData as String: data] as CFDictionary
			)
		}
		return addStatus
	}
}
