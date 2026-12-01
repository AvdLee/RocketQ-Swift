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
  }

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
}
