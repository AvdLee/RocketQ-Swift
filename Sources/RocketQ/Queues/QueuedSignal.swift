import Foundation

/// A signal that is waiting to be delivered to RocketQ. Kept in memory only.
struct QueuedSignal: Codable, Sendable, Equatable, Identifiable {
  /// Doubles as the idempotency key, so a retried delivery is never counted twice.
  let id: UUID
  /// The signal name, for example `first_compress_complete`.
  let name: String
  /// Optional string properties attached to the signal.
  let properties: [String: String]?
  /// When the signal occurred, in milliseconds since the Unix epoch.
  let occurredAtMs: Int

  /// Creates a signal. A new random `id` is generated unless one is provided.
  init(id: UUID = UUID(), name: String, properties: [String: String]?, occurredAtMs: Int) {
    self.id = id
    self.name = name
    self.properties = properties
    self.occurredAtMs = occurredAtMs
  }
}
