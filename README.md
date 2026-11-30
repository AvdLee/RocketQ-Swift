# RocketSales Swift SDK

![Swift](https://img.shields.io/badge/Swift-6.0-orange.svg)
![Platforms](https://img.shields.io/badge/Platforms-iOS%2015%20%7C%20macOS%2012%20%7C%20tvOS%2015%20%7C%20watchOS%208%20%7C%20visionOS%201-blue.svg)
![License](https://img.shields.io/badge/License-MIT-green.svg)
![CI](https://img.shields.io/github/actions/workflow/status/AvdLee/RocketSales-Swift/ci.yml?branch=main&label=CI)

RocketSales turns subscription lifecycle events into email. This Swift package collects the email address a customer enters in your app, stores it in RevenueCat, and registers a double opt-in signup with the RocketSales backend. Only confirmed addresses receive lifecycle email.

## Installation

Add the package in Xcode (**File → Add Package Dependencies**) or in your `Package.swift`:

```swift
.package(url: "https://github.com/AvdLee/RocketSales-Swift", from: "0.2.1")
```

This repository is private. Xcode must have access to your GitHub account (or a token with `repo` scope) to resolve the package.

## Quick start

```swift
import RevenueCat
import RocketSales

// After Purchases.configure(...)
RocketSales.configure(
    apiKey: "rs_pub_...",
    revenueCat: RevenueCatLink(
        appUserID: { Purchases.isConfigured ? Purchases.shared.appUserID : nil },
        setEmail: { Purchases.shared.attribution.setEmail($0) }
    )
)

// After the customer opts in on your sign-up form
RocketSales.shared.collect(
    email: email,
    consentText: "Email me about my account and trial"
)
```

UIKit: call `RocketSales.configure` from `application(_:didFinishLaunchingWithOptions:)` after RevenueCat is configured.

## Let your AI agent set it up

```text
Add the Swift package https://github.com/AvdLee/RocketSales-Swift (from 0.2.1) to my iOS app.
After Purchases.configure, call RocketSales.configure(apiKey: "rs_pub_...", revenueCat: RevenueCatLink(appUserID: { Purchases.isConfigured ? Purchases.shared.appUserID : nil }, setEmail: { Purchases.shared.attribution.setEmail($0) })) with my RocketSales public key.
When the user submits the optional email field on onboarding, call RocketSales.shared.collect(email:consentText:)
with consent copy like "Email me about my account and trial". Do not require email to use the app.
```

## How double opt-in works

1. Your app calls `collect(email:consentText:)`.
2. The SDK sends the email to RevenueCat (`setEmail`) and enqueues a signup for RocketSales.
3. RocketSales emails a confirmation link to that address.
4. Only after the customer confirms do they receive lifecycle email from your sequences.

## Signals

Post in-app events for experiment timing and future lifecycle triggers:

```swift
RocketSales.shared.signal("first_compress_complete", properties: ["codec": "hevc"])
```

By default the SDK also posts foreground/background activity (no extra code):

| Signal | When |
| --- | --- |
| `app.didBecomeActive` | App entered the foreground |
| `app.didEnterBackground` | App left the foreground |

These names are on `StandardSignals`. Disable them with `Configuration(trackAppLifecycle: false)`.

Signals use the same public API key, idempotency header, and rate limits. They are queued and retried like sign-ups, but they never send email.

## Consent and privacy

The SDK sends:

| Field | Purpose |
| --- | --- |
| Email | Double opt-in and lifecycle email |
| RevenueCat `app_user_id` | Tie signup to the subscription customer |
| Random install ID (Keychain) | Deduplication and abuse resistance |
| Debug / release flag | Environment separation |

We do **not** use IDFA, IDFV, or ATT.

**Consent guidance:** show a clear line that the address is for emails about their account and trial. Never require email to use the app.

## Debugging

- Use `RocketSales.configure(apiKey:logLevel: .debug)` for verbose `os.Logger` output.
- Invalid API keys (must start with `rs_pub_`) disable the SDK without crashing.
- Pending signups persist under Application Support `RocketSales/` and flush on launch, foreground, background, and when the network returns.

## Security model

- Ship the **public** write-only key (`rs_pub_...`) in the app binary.
- RocketSales enforces rate limits and bundle ID checks server-side.
- Rotate compromised keys in the RocketSales dashboard.

## FAQ

**Do I need this if I only use RevenueCat email?**  
RocketSales adds double opt-in and connects your in-app email capture to lifecycle sequences.

**Why `RevenueCatLink` instead of a RevenueCat dependency?**  
SwiftPM rejects an app that links both `purchases-ios` and `purchases-ios-spm`. RocketSales imports neither, so it works with whichever one your app uses.

**What if RevenueCat is not configured yet?**  
`collect` logs an error and skips the signup until `Purchases.configure` has run.

**Can I use a custom endpoint?**  
Yes — pass `Configuration(endpoint: ...)` to `RocketSales.configure(_:)`.

## License

MIT — see [LICENSE](LICENSE).