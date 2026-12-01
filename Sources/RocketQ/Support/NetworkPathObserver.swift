import Foundation
import Network

/// Calls a handler every time the device regains a usable network path.
///
/// Monitoring stops when the instance is deallocated.
final class NetworkPathObserver: Sendable {
  private let monitor = NWPathMonitor()

  /// Starts monitoring immediately. The handler runs on a private background queue.
  init(onPathSatisfied: @escaping @Sendable () -> Void) {
    monitor.pathUpdateHandler = { path in
      guard path.status == .satisfied else { return }
      onPathSatisfied()
    }
    monitor.start(queue: DispatchQueue(label: "app.rocketq.sdk.network"))
  }

  deinit {
    monitor.cancel()
  }
}
