import Foundation
import Security

struct DeviceIdentity: Sendable {
  private let service: String
  private let account: String

  init(
    service: String = "com.rockettools.RocketSales",
    account: String = "device-id",
    userDefaults: UserDefaults? = nil
  ) {
    self.service = service
    self.account = account
    _ = userDefaults
  }

  func deviceID() -> String {
    if let existing = loadKeychain() {
      return existing
    }
    let newID = UUID().uuidString.lowercased()
    saveKeychain(newID)
    return newID
  }

  private func loadKeychain() -> String? {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
      kSecReturnData as String: true,
      kSecMatchLimit as String: kSecMatchLimitOne,
    ]
    var item: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &item)
    guard status == errSecSuccess, let data = item as? Data else { return nil }
    return String(data: data, encoding: .utf8)
  }

  private func saveKeychain(_ value: String) {
    let data = Data(value.utf8)
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
      kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
    ]
    var attributes: [String: Any] = query
    attributes[kSecValueData as String] = data
    let addStatus = SecItemAdd(attributes as CFDictionary, nil)
    if addStatus == errSecDuplicateItem {
      let update: [String: Any] = [kSecValueData as String: data]
      SecItemUpdate(query as CFDictionary, update as CFDictionary)
    }
  }
}