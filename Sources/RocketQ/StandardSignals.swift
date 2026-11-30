import Foundation

/// Reserved names the SDK posts automatically when `Configuration.trackAppLifecycle` is true (default).
public enum StandardSignals {
  public static let didBecomeActive = "app.didBecomeActive"
  public static let didEnterBackground = "app.didEnterBackground"
}