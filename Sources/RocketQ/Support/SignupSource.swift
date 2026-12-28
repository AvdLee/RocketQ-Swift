import Foundation

/// The name of the place in the host app where an email was collected.
///
/// Restricted to a short identifier, so a sentence, a name or an address cannot end up in RocketQ's reports by accident.
/// The server applies the same rule.
enum SignupSource {
	private static let maximumLength = 40

	/// The trimmed name, or `nil` when it is empty, too long or has other characters than ASCII letters, numbers,
	/// `_`, `-`, `.` and `:`.
	static func cleaned(_ name: String) -> String? {
		let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
		guard let first = trimmed.first, first.isASCII, first.isLetter || first.isNumber else { return nil }
		guard trimmed.count <= maximumLength else { return nil }
		let isAllowed = trimmed.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "_-.:".contains($0)) }
		return isAllowed ? trimmed : nil
	}
}
