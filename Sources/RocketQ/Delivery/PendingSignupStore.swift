import Foundation

/// Persists the single undelivered signup as JSON so it survives app restarts.
///
/// Persistence is best effort: failures are logged and never crash the host app.
struct PendingSignupStore: Sendable {
	private static let fileName = "pending-signup.json"

	/// Writes atomically and, where the platform supports it, encrypts the file until the first unlock after boot.
	/// That is the level that still lets a retry run when the app launches in the background.
	private static let writeOptions: Data.WritingOptions = {
		#if os(macOS)
		[.atomic]
		#else
		[.atomic, .completeFileProtectionUntilFirstUserAuthentication]
		#endif
	}()

	private let directoryURL: URL
	private let logger: RocketQLogger

	/// Creates a store that keeps its file inside `directoryURL`.
	init(directoryURL: URL, logger: RocketQLogger = RocketQLogger(level: .none)) {
		self.directoryURL = directoryURL
		self.logger = logger
	}

	/// The location of the JSON file.
	var fileURL: URL {
		directoryURL.appendingPathComponent(Self.fileName, isDirectory: false)
	}

	/// Loads the persisted signup, or `nil` when nothing usable is stored.
	func load() -> PendingSignup? {
		guard let data = try? Data(contentsOf: fileURL) else { return nil }
		return try? JSONDecoder().decode(PendingSignup.self, from: data)
	}

	/// Atomically replaces the persisted signup.
	func save(_ signup: PendingSignup) {
		do {
			try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
			try JSONEncoder().encode(signup).write(to: fileURL, options: Self.writeOptions)
			// The file holds an email address and is only a retry buffer, so keep it out of device backups.
			var directory = directoryURL
			var values = URLResourceValues()
			values.isExcludedFromBackup = true
			try directory.setResourceValues(values)
		} catch {
			logger.warning("Failed to persist pending signup: \(error.localizedDescription)")
		}
	}

	/// Removes the persisted signup.
	func clear() {
		try? FileManager.default.removeItem(at: fileURL)
	}
}
