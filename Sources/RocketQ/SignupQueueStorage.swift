import Foundation

struct SignupQueueStorage: Sendable {
  private let directoryURL: URL
  private let fileName = "pending-signups.json"

  init(directoryURL: URL) {
    self.directoryURL = directoryURL
  }

  var fileURL: URL {
    directoryURL.appendingPathComponent(fileName, isDirectory: false)
  }

  func load() -> [QueuedSignup] {
    guard let data = try? Data(contentsOf: fileURL) else { return [] }
    return (try? JSONDecoder().decode([QueuedSignup].self, from: data)) ?? []
  }

  func save(_ signups: [QueuedSignup]) {
    do {
      try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
      let data = try JSONEncoder().encode(signups)
      try data.write(to: fileURL, options: .atomic)
    } catch {
      // Persistence failures should not crash the host app.
    }
  }
}