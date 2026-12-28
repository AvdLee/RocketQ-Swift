import Foundation

/// Static facts about the running client, sent to the backend with every request.
enum ClientMetadata {
	/// The value of the `X-Platform` header.
	static var platform: String {
		#if os(iOS)
		"ios"
		#elseif os(macOS)
		"macos"
		#elseif os(tvOS)
		"tvos"
		#elseif os(watchOS)
		"watchos"
		#elseif os(visionOS)
		"visionos"
		#else
		"unknown"
		#endif
	}

	/// The host app's marketing version (`CFBundleShortVersionString`), `nil` when the bundle has none.
	static var appVersion: String? {
		Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
	}

	/// Separates debug traffic from production traffic on the backend.
	static var environment: String {
		#if DEBUG
		"debug"
		#else
		"release"
		#endif
	}
}
