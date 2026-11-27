import Foundation

enum EmailValidator {
  static let maxLength = 254

  static func normalized(_ raw: String) -> String {
    raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
  }

  static func isValid(_ email: String) -> Bool {
    guard !email.isEmpty, email.count <= maxLength else { return false }
    let parts = email.split(separator: "@", omittingEmptySubsequences: false)
    guard parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty else { return false }
    let domain = String(parts[1])
    guard domain.contains(".") else { return false }
    return !domain.hasPrefix(".") && !domain.hasSuffix(".")
  }
}