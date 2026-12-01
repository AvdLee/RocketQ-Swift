import Foundation

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Forwards "the app became active" and "the app left the foreground" events to closures.
///
/// The observation lasts as long as the instance lives, so owners need no `deinit` of their own.
/// On platforms without UIKit or AppKit (for example watchOS) the observer is inert.
final class AppLifecycleObserver: Sendable {
  private let tokens = Locked<[any NSObjectProtocol]>([])

  /// Starts observing immediately.
  ///
  /// The handlers run on whichever thread posts the notification, so they must be safe to call from anywhere.
  init(
    onDidBecomeActive: @escaping @Sendable () -> Void,
    onDidEnterBackground: @escaping @Sendable () -> Void
  ) {
    #if canImport(UIKit)
    let becomeActive = UIApplication.didBecomeActiveNotification
    let enterBackground = UIApplication.didEnterBackgroundNotification
    #elseif canImport(AppKit)
    let becomeActive = NSApplication.didBecomeActiveNotification
    let enterBackground = NSApplication.didResignActiveNotification
    #endif

    #if canImport(UIKit) || canImport(AppKit)
    let center = NotificationCenter.default
    let observers = [
      center.addObserver(forName: becomeActive, object: nil, queue: nil) { _ in onDidBecomeActive() },
      center.addObserver(forName: enterBackground, object: nil, queue: nil) { _ in onDidEnterBackground() },
    ]
    tokens.withLock { $0 = observers }
    #endif
  }

  deinit {
    let observers = tokens.withLock { $0 }
    for observer in observers {
      NotificationCenter.default.removeObserver(observer)
    }
  }
}
