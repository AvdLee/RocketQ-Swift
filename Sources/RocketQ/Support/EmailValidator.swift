import Foundation

/// Performs a deliberately lenient, structural check on email addresses.
///
/// The goal is to reject obvious typos before they reach the network, not to implement RFC 5322. The double opt-in
/// confirmation email is the real proof that an address is valid.
enum EmailValidator {
  /// The maximum length of an email address, as defined by RFC 5321.
  static let maxLength = 254

  /// Trims surrounding whitespace and lowercases the address.
  static func normalized(_ raw: String) -> String {
    raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
  }

  /// Returns whether `email` has exactly one `@`, a non-empty local part, and a dotted domain.
  ///
  /// Expects an address that already went through ``normalized(_:)``.
  static func isValid(_ email: String) -> Bool {
    guard !email.isEmpty, email.count <= maxLength else { return false }
    let parts = email.split(separator: "@", omittingEmptySubsequences: false)
    guard parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty else { return false }
    let domain = parts[1]
    guard domain.contains(".") else { return false }
    return !domain.hasPrefix(".") && !domain.hasSuffix(".")
  }
}
