import Foundation

/// A small HTTP client for the RocketQ API.
///
/// The client never throws: every outcome is mapped to an ``APIResult`` so the delivery code can decide what to do next.
struct APIClient: Sendable {
	/// How long a single request may take before it counts as a retryable failure, in seconds.
	private static let requestTimeout: TimeInterval = 30

	private let session: URLSession
	private let logger: RocketQLogger
	private let apiKey: String
	private let endpoint: URL

	/// Creates a client that talks to `endpoint` using `apiKey`.
	init(
		apiKey: String,
		endpoint: URL,
		logger: RocketQLogger,
		session: URLSession = .shared
	) {
		self.apiKey = apiKey
		self.endpoint = endpoint
		self.logger = logger
		self.session = session
	}

	/// Delivers a pending signup to `POST /v1/signups`.
	func submit(signup: PendingSignup, appUserID: String, deviceID: String) async -> APIResult {
		let body = SignupRequestBody(
			email: signup.email,
			appUserID: appUserID,
			deviceID: deviceID,
			environment: ClientMetadata.environment,
			consentText: signup.consentText,
			collectedAt: signup.collectedAtMs,
			source: signup.source,
			appVersion: signup.appVersion
		)
		return await post(body, to: "signups", idempotencyKey: signup.id)
	}

	/// Delivers an outgoing signal to `POST /v1/signals`.
	func submit(signal: OutgoingSignal, appUserID: String, deviceID: String) async -> APIResult {
		let body = SignalRequestBody(
			name: signal.name,
			appUserID: appUserID,
			deviceID: deviceID,
			environment: ClientMetadata.environment,
			properties: signal.properties,
			occurredAt: signal.occurredAtMs,
			appVersion: ClientMetadata.appVersion
		)
		return await post(body, to: "signals", idempotencyKey: signal.id)
	}

	private func post(_ body: some Encodable, to resource: String, idempotencyKey: UUID) async -> APIResult {
		var request = URLRequest(url: endpoint.appendingPathComponent("v1").appendingPathComponent(resource))
		request.httpMethod = "POST"
		request.timeoutInterval = Self.requestTimeout
		// The API is authenticated with a bearer key; never attach or store cookies.
		request.httpShouldHandleCookies = false
		request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
		request.setValue("application/json", forHTTPHeaderField: "Content-Type")
		request.setValue(ClientMetadata.platform, forHTTPHeaderField: "X-Platform")
		request.setValue(SDKVersion.version, forHTTPHeaderField: "X-Version")
		request.setValue(idempotencyKey.uuidString.lowercased(), forHTTPHeaderField: "X-Idempotency-Key")
		if let bundleID = Bundle.main.bundleIdentifier {
			request.setValue(bundleID, forHTTPHeaderField: "X-Client-Bundle-ID")
		}

		do {
			request.httpBody = try JSONEncoder().encode(body)
		} catch {
			logger.error("Failed to encode \(resource) body: \(error.localizedDescription)")
			return .retryable(after: nil)
		}

		do {
			let (data, response) = try await session.data(for: request)
			guard let http = response as? HTTPURLResponse else { return .retryable(after: nil) }
			return result(for: http, data: data)
		} catch {
			logger.debug("Network error submitting \(resource): \(error.localizedDescription)")
			return .retryable(after: nil)
		}
	}

	/// Maps an HTTP response to an ``APIResult``. Any status that is not explicitly handled is treated as retryable.
	private func result(for response: HTTPURLResponse, data: Data) -> APIResult {
		switch response.statusCode {
		case 202:
			return .accepted
		case 429:
			return .retryable(after: retryAfter(in: response))
		case 400, 401, 403, 404, 422:
			let message =
				errorMessage(in: data) ?? HTTPURLResponse.localizedString(forStatusCode: response.statusCode)
			return .rejected(message)
		default:
			return .retryable(after: nil)
		}
	}

	/// Parses a `Retry-After` given in seconds. The HTTP-date form is ignored.
	private func retryAfter(in response: HTTPURLResponse) -> TimeInterval? {
		guard let value = response.value(forHTTPHeaderField: "Retry-After") else { return nil }
		return TimeInterval(value.trimmingCharacters(in: .whitespaces)).flatMap { $0.isFinite && $0 >= 0 ? $0 : nil }
	}

	private func errorMessage(in data: Data) -> String? {
		try? JSONDecoder().decode(APIErrorResponse.self, from: data).error
	}
}
