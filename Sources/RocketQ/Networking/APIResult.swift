import Foundation

/// The outcome of a single delivery attempt to the RocketQ API.
enum APIResult: Sendable, Equatable {
	/// The backend accepted the request (HTTP 202).
	case accepted

	/// The backend rejected the request permanently (HTTP 400, 401, 403, 404, or 422). Retrying will not help.
	case rejected(String)

	/// The request failed in a way that a later attempt may fix: a network error, a server error, an unexpected status,
	/// or a rate limit. `after` carries the server's `Retry-After` in seconds when it sent one.
	case retryable(after: TimeInterval?)
}
