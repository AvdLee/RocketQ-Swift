import Foundation

@testable import RocketQ

/// Records the requests a stub handler receives.
final class RequestRecorder: Sendable {
  private let storage = Locked<[URLRequest]>([])

  var requests: [URLRequest] { storage.withLock { $0 } }
  var count: Int { requests.count }
  var isEmpty: Bool { requests.isEmpty }
  var last: URLRequest? { requests.last }

  func record(_ request: URLRequest) {
    storage.withLock { $0.append(request) }
  }
}

extension URLRequest {
  /// The body of the request. `URLSession` moves `httpBody` into a stream before it reaches a `URLProtocol`.
  var bodyData: Data? {
    if let httpBody {
      return httpBody
    }
    guard let stream = httpBodyStream else { return nil }
    stream.open()
    defer { stream.close() }

    var data = Data()
    let bufferSize = 1_024
    var buffer = [UInt8](repeating: 0, count: bufferSize)
    while stream.hasBytesAvailable {
      let read = stream.read(&buffer, maxLength: bufferSize)
      if read <= 0 { break }
      data.append(buffer, count: read)
    }
    return data
  }

  /// The body decoded as a JSON object.
  var jsonBody: [String: Any]? {
    guard let bodyData else { return nil }
    return (try? JSONSerialization.jsonObject(with: bodyData)) as? [String: Any]
  }
}
