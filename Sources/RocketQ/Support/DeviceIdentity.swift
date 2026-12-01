import Foundation
import Security

/// Provides a random, per-install identifier that is stored in the Keychain.
///
/// The identifier is used for deduplication and abuse resistance on the RocketQ backend. It is not derived from
/// any hardware or advertising identifier (no IDFA, no IDFV), so it never leaves the app's own Keychain scope.
struct DeviceIdentity: Sendable {
  /// Keychain service name.
  ///
  /// This value predates the RocketQ rename and is intentionally kept: changing it would orphan the identifier of
  /// every existing install and make them look like new devices to the backend.
  static let defaultService = "com.rockettools.RocketQ"

  private let service: String
  private let account: String
  private let cache = Locked<String?>(nil)

  /// Creates an identity store for the given Keychain `service` and `account`.
  init(service: String = DeviceIdentity.defaultService, account: String = "device-id") {
    self.service = service
    self.account = account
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
      kSecAttrAccount as String: account,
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
