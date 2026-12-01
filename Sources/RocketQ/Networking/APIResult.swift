/// The outcome of a single delivery attempt to the RocketQ API.
///
/// Queues use the result to decide whether to drop an item, retry it later, or back off.
enum APIResult: Sendable, Equatable {
  /// The backend accepted the request (HTTP 202).
  case accepted

  /// The backend rejected the request permanently (HTTP 400, 401, 403, 404, or 422). Retrying will not help.
  case clientError(String)

  /// The backend asked the client to slow down (HTTP 429).
  case rateLimited(retryAfterSeconds: Int)

  /// The backend failed or returned an unexpected status. Retrying later may succeed.
  case serverError

  /// The request never produced a usable response. Retrying later may succeed.
  case networkError
}
