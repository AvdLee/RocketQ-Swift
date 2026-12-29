import Foundation
import Security
import Testing

@testable import RocketQ

@Suite("DeviceIdentity")
struct DeviceIdentityTests {
	private func makeService() -> String {
		"app.rocketq.sdk.tests.\(UUID().uuidString)"
	}

	private func deleteKeychainItem(service: String) {
		let query: [String: Any] = [
			kSecClass as String: kSecClassGenericPassword,
			kSecAttrService as String: service,
			kSecAttrAccount as String: "device-id",
		]
		SecItemDelete(query as CFDictionary)
		#if os(macOS)
		var dataProtectionQuery = query
		dataProtectionQuery[kSecUseDataProtectionKeychain as String] = true
		SecItemDelete(dataProtectionQuery as CFDictionary)
		#endif
	}

	#if os(macOS)
	private func makeIdentity(service: String, suite: String) -> DeviceIdentity {
		DeviceIdentity(service: service, defaultsSuiteName: suite)
	}

	/// A defaults suite that the test removes again with `cleanUp()`.
	private struct TestDefaults {
		let suite = "app.rocketq.sdk.tests.\(UUID().uuidString)"
		var defaults: UserDefaults { UserDefaults(suiteName: suite)! }

		func cleanUp() {
			defaults.removePersistentDomain(forName: suite)
		}
	}
	#endif

	@Test("The identifier is a lowercase UUID")
	func identifierFormat() throws {
		let service = makeService()
		defer { deleteKeychainItem(service: service) }

		let identifier = DeviceIdentity(service: service).deviceID()

		let uuid = try #require(UUID(uuidString: identifier))
		#expect(identifier == uuid.uuidString.lowercased())
	}

	@Test("The identifier is stable across calls and instances")
	func identifierIsStable() {
		let service = makeService()
		defer { deleteKeychainItem(service: service) }

		let first = DeviceIdentity(service: service)
		let identifier = first.deviceID()

		#expect(first.deviceID() == identifier)
		#expect(DeviceIdentity(service: service).deviceID() == identifier)
	}

	@Test("Different services get different identifiers")
	func identifiersAreScopedToTheService() {
		let serviceA = makeService()
		let serviceB = makeService()
		defer {
			deleteKeychainItem(service: serviceA)
			deleteKeychainItem(service: serviceB)
		}

		#expect(DeviceIdentity(service: serviceA).deviceID() != DeviceIdentity(service: serviceB).deviceID())
	}

	#if os(macOS)
	/// Reading another app's item in the legacy Keychain shows a password prompt, so it must never be queried.
	@Test("An identifier in the legacy macOS Keychain is ignored")
	func legacyKeychainIdentifierIsIgnored() {
		let service = makeService()
		let testDefaults = TestDefaults()
		defer {
			deleteKeychainItem(service: service)
			testDefaults.cleanUp()
		}
		let legacyID = UUID().uuidString.lowercased()
		let attributes: [String: Any] = [
			kSecClass as String: kSecClassGenericPassword,
			kSecAttrService as String: service,
			kSecAttrAccount as String: "device-id",
			kSecValueData as String: Data(legacyID.utf8),
		]
		#expect(SecItemAdd(attributes as CFDictionary, nil) == errSecSuccess)

		#expect(makeIdentity(service: service, suite: testDefaults.suite).deviceID() != legacyID)
	}

	@Test("An identifier kept in UserDefaults is used and stays stable")
	func userDefaultsIdentifierIsUsed() {
		let service = makeService()
		let testDefaults = TestDefaults()
		defer {
			deleteKeychainItem(service: service)
			testDefaults.cleanUp()
		}
		let storedID = UUID().uuidString.lowercased()
		testDefaults.defaults.set(storedID, forKey: "\(service).device-id")

		#expect(makeIdentity(service: service, suite: testDefaults.suite).deviceID() == storedID)
		#expect(makeIdentity(service: service, suite: testDefaults.suite).deviceID() == storedID)
	}

	@Test("The identifier is stable across instances sharing the same defaults")
	func identifierIsStableWithInjectedDefaults() {
		let service = makeService()
		let testDefaults = TestDefaults()
		defer {
			deleteKeychainItem(service: service)
			testDefaults.cleanUp()
		}

		let identifier = makeIdentity(service: service, suite: testDefaults.suite).deviceID()

		#expect(makeIdentity(service: service, suite: testDefaults.suite).deviceID() == identifier)
	}

	@Test("The legacy Keychain is never written to")
	func legacyKeychainIsNotWritten() {
		let service = makeService()
		let testDefaults = TestDefaults()
		defer {
			deleteKeychainItem(service: service)
			testDefaults.cleanUp()
		}

		_ = makeIdentity(service: service, suite: testDefaults.suite).deviceID()

		let query: [String: Any] = [
			kSecClass as String: kSecClassGenericPassword,
			kSecAttrService as String: service,
			kSecAttrAccount as String: "device-id",
			kSecMatchLimit as String: kSecMatchLimitOne,
		]
		#expect(SecItemCopyMatching(query as CFDictionary, nil) == errSecItemNotFound)
	}
	#endif
}
