import Foundation

/// Persists pending signups as JSON so they survive app restarts.
///
/// Persistence is best effort: failures are logged and never crash the host app.
struct SignupQueueStorage: Sendable {
  private static let fileName = "pending-signups.json"

  private let directoryURL: URL
  private let logger: RocketQLogger

  /// Creates storage that keeps its file inside `directoryURL`.
  init(directoryURL: URL, logger: RocketQLogger = RocketQLogger(level: .none)) {
    self.directoryURL = directoryURL
    self.logger = logger
  }

  /// The location of the JSON file.
  var fileURL: URL {
    directoryURL.appendingPathComponent(Self.fileName, isDirectory: false)
  }

  /// Loads the persisted signups, or an empty array when nothing usable is stored.
  func load() -> [QueuedSignup] {
    guard let data = try? Data(contentsOf: fileURL) else { return [] }
    return (try? JSONDecoder().decode([QueuedSignup].self, from: data)) ?? []
  }

  /// Atomically replaces the persisted signups.
  func save(_ signups: [QueuedSignup]) {
    do {
      try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
      let data = try JSONEncoder().encode(signups)
      try data.write(to: fileURL, options: .atomic)
    } catch {
      logger.warning("Failed to persist pending signups: \(error.localizedDescription)")
    }
  }
}
