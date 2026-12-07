# Copilot instructions: RocketQ Swift SDK

Review changes with the product concept and constraints below in mind. Prioritize correctness, concurrency safety,
privacy, and public API stability over style; formatting (including tab indentation) is enforced by `swift format` and SwiftLint in CI, so do not
comment on it.

## What this package is

RocketQ ([rocketq.app](https://rocketq.app)) turns subscription lifecycle events into email. This package is its Swift SDK
for iOS, macOS, tvOS, watchOS, and visionOS apps that use RevenueCat.

The flow:

1. The host app calls `RocketQ.configure(apiKey:revenueCat:)` once at launch, after RevenueCat is configured.
2. The customer opts in to email. The app calls `RocketQ.shared.collect(email:consentText:)`.
3. The SDK normalizes and validates the address, stores it on the customer's RevenueCat profile (`setEmail`), and sends a signup.
4. `SignupDelivery` delivers `POST /v1/signups` to the RocketQ backend. The SDK keeps a single pending signup (the latest email wins); if delivery fails it stays on disk and is retried on the next app launch and on the next `collect`. There is deliberately no queue, timer, or backoff.
5. RocketQ emails a confirmation link (**double opt-in**). Only confirmed addresses ever receive lifecycle email.

`RocketQ.shared.signal(_:properties:)` additionally posts in-app events (`POST /v1/signals`) for experiment timing and
future lifecycle triggers. Signals never send email. The SDK posts no foreground or background events: RocketQ reads when a
customer last opened the app from RevenueCat's `last_seen_at`.

The SDK is open source (MIT). The backend is a separate, closed-source service.

## Architecture

- `Sources/RocketQ/Public/`: the entire public API (`RocketQ`, `RevenueCatLink`, `LogLevel`).
- `Sources/RocketQ/Networking/`: `APIClient` maps every HTTP outcome to an `APIResult` (it never throws).
- `Sources/RocketQ/Delivery/`: `SignupDelivery` (actor, one pending signup persisted by `PendingSignupStore`) and `SignalDelivery` (stateless, sends each signal immediately with up to three attempts, never persisted).
- `Sources/RocketQ/Support/`: small internals (`Locked`, `DeviceIdentity`, `EmailValidator`, clock, logger).

## Design constraints to enforce

- **No dependencies.** RocketQ must never import RevenueCat or any third-party package. SwiftPM rejects apps that link both `purchases-ios` and `purchases-ios-spm`, which is why the host app passes closures via `RevenueCatLink`.
- **Never crash or block the host app.** No `fatalError`, `try!`, or force unwraps on runtime data. Public methods return immediately, never throw, and do their work in the background. Failures are logged and swallowed.
- **Privacy.** Never log email addresses, App User IDs, or API keys. Never use IDFA, IDFV, or ATT. The only identifiers sent are the RevenueCat App User ID and a random per-install ID stored in the Keychain (on macOS builds without a Keychain entitlement: `UserDefaults`).
- **Consent.** The SDK must not email-enable anyone without double opt-in, and must not make email required for using the host app.
- **Idempotency.** Every signup and signal has a stable `id` that is sent as `X-Idempotency-Key`. Retries must reuse it; never regenerate it.
- **Stay simple.** Do not reintroduce queues, timers, or background retry loops. A newer signup may replace the pending one while a request is in flight, so after any `await` compare by `id` before clearing state.
- **Public API stability.** Anything `public` is source-breaking if changed. Flag removals, renames, and new required parameters. New public declarations need `///` documentation and a README mention if user-facing.
- **Deployment targets** are iOS 15 / macOS 12 / tvOS 15 / watchOS 9 / visionOS 1. Flag APIs that need newer OS versions without `#available` gating (for example `Mutex`, `Task.sleep(for:)`, `OSAllocatedUnfairLock`).

## Swift concurrency

- Swift 6 language mode with strict concurrency. Flag any new `@unchecked Sendable`, `nonisolated(unsafe)`, `@preconcurrency`, or `Task.detached` unless a comment documents the safety invariant.
- Shared mutable state belongs in an `actor` or the `Locked` wrapper. `RocketQ.shared` is `Sendable` and callable from any thread.
- Do not recommend `@MainActor` as a blanket fix: the SDK has no UI and must not hop to the main thread.
- Prefer structured concurrency. Unstructured `Task { }` is acceptable for fire-and-forget bridging from synchronous public APIs.

## Tests

Swift Testing only (`@Suite`, `@Test`, `#expect`, `#require`), no XCTest. Tests run in parallel; only tests that touch
the `RocketQ.shared` singleton are serialized (under `SharedInstanceTests`). Flag fixed `sleep` waits (use `waitUntil`),
shared global state between tests, and behavior changes without a test.
