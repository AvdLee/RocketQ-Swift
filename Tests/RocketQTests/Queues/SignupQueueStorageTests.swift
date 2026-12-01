import Foundation
import Testing

@testable import RocketQ

@Suite("SignupQueueStorage")
struct SignupQueueStorageTests {
  @Test("Saved signups round-trip")
  func roundTrip() {
    let storage = SignupQueueStorage(directoryURL: makeTemporaryDirectory())
    let signups = [
      QueuedSignup(email: "a@example.com", consentText: "yes", collectedAtMs: 1),
      QueuedSignup(
        email: "b@example.com", consentText: nil, collectedAtMs: 2, sessionFailureCount: 3, nextRetryAtMs: 99),
    ]

    storage.save(signups)

    #expect(storage.load() == signups)
  }

  @Test("A missing file loads as an empty queue")
  func missingFile() {
    let storage = SignupQueueStorage(directoryURL: makeTemporaryDirectory())
    #expect(storage.load().isEmpty)
  }

  @Test("A corrupt file loads as an empty queue instead of crashing")
  func corruptFile() throws {
    let directory = makeTemporaryDirectory()
    let storage = SignupQueueStorage(directoryURL: directory)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try Data("not json".utf8).write(to: storage.fileURL)

    #expect(storage.load().isEmpty)
  }
}
