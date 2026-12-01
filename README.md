# RocketQ Swift SDK

[![Swift](https://img.shields.io/badge/Swift-6.4-orange.svg)](https://www.swift.org)
[![Platforms](https://img.shields.io/badge/Platforms-iOS%2015%20%7C%20macOS%2012%20%7C%20tvOS%2015%20%7C%20watchOS%209%20%7C%20visionOS%201-blue.svg)](Package.swift)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![CI](https://img.shields.io/github/actions/workflow/status/AvdLee/RocketQ-Swift/ci.yml?branch=main&label=CI)](https://github.com/AvdLee/RocketQ-Swift/actions/workflows/ci.yml)
[![Sponsor](https://img.shields.io/github/sponsors/AvdLee?label=Sponsor&logo=githubsponsors&color=ea4aaa)](https://github.com/sponsors/AvdLee)

[RocketQ](https://rocketq.app) turns subscription lifecycle events into email. This Swift package collects the email address a customer enters in your app, stores it in RevenueCat, and registers a double opt-in signup with the RocketQ backend. Only confirmed addresses receive lifecycle email.

The SDK is open source under the MIT license. Sending lifecycle email requires a [RocketQ](https://rocketq.app) account, which provides your public API key.

## Requirements

- Swift 6.4 or later (Xcode with the Swift 6.4 toolchain)
- iOS 15, macOS 12, tvOS 15, watchOS 9, or visionOS 1 and later
- [RevenueCat](https://www.revenuecat.com) configured in your app

## Installation

Add the package in Xcode (**File → Add Package Dependencies**) or in your `Package.swift`:

```swift
.package(url: "https://github.com/AvdLee/RocketQ-Swift", from: "0.5.0")
```

## Quick start

```swift
import RevenueCat
import RocketQ

// After Purchases.configure(...)
RocketQ.configure(
    apiKey: "rq_pub_...",
    revenueCat: RevenueCatLink(
        appUserID: { Purchases.isConfigured ? Purchases.shared.appUserID : nil },
        setEmail: { Purchases.shared.attribution.setEmail($0) }
    )
)

// After the customer opts in on your sign-up form
RocketQ.shared.collect(
    email: email,
    consentText: "Email me about my account and trial"
)
```

UIKit: call `RocketQ.configure` from `application(_:didFinishLaunchingWithOptions:)` after RevenueCat is configured.

## Let your AI agent set it up

```text
Add the Swift package https://github.com/AvdLee/RocketQ-Swift (from 0.5.0) to my iOS app.
After Purchases.configure, call RocketQ.configure(apiKey: "rq_pub_...", revenueCat: RevenueCatLink(appUserID: { Purchases.isConfigured ? Purchases.shared.appUserID : nil }, setEmail: { Purchases.shared.attribution.setEmail($0) })) with my RocketQ public key.
When the user submits the optional email field on onboarding, call RocketQ.shared.collect(email:consentText:)
with consent copy like "Email me about my account and trial". Do not require email to use the app.
```

## How double opt-in works

1. Your app calls `collect(email:consentText:)`.
2. The SDK sends the email to RevenueCat (`setEmail`) and enqueues a signup for RocketQ.
3. RocketQ emails a confirmation link to that address.
4. Only after the customer confirms do they receive lifecycle email from your sequences.

## Signals

Post in-app events for experiment timing and future lifecycle triggers:

```swift
RocketQ.shared.signal("first_compress_complete", properties: ["codec": "hevc"])
```

The SDK posts no foreground or background events. RocketQ reads when a customer last opened the app from RevenueCat (`last_seen_at`), so it works for every app without extra requests.

Signals use the same public API key, idempotency header, and rate limits. They are queued and retried like sign-ups, but they never send email. Unlike sign-ups, pending signals are kept in memory only, so signals still queued when the app is terminated are lost.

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

- Use `RocketQ.configure(apiKey:logLevel: .debug)` for verbose `os.Logger` output.
- Invalid API keys (must start with `rq_pub_`) disable the SDK without crashing.
- Pending signups persist under Application Support `RocketQ/` and flush on launch, foreground, background, and when the network returns.

## Security model

- Ship the **public** write-only key (`rq_pub_...`) in the app binary.
- RocketQ enforces rate limits and bundle ID checks server-side.
- Rotate compromised keys in the RocketQ dashboard.

## FAQ

**Do I need this if I only use RevenueCat email?**  
RocketQ adds double opt-in and connects your in-app email capture to lifecycle sequences.

**Why `RevenueCatLink` instead of a RevenueCat dependency?**  
SwiftPM rejects an app that links both `purchases-ios` and `purchases-ios-spm`. RocketQ imports neither, so it works with whichever one your app uses.

**What if RevenueCat is not configured yet?**  
`collect` logs an error and skips the signup until `Purchases.configure` has run.

**Can I use a custom endpoint?**  
Yes — pass `Configuration(endpoint: ...)` to `RocketQ.configure(_:)`.

## Contributing

Contributions are welcome. Please read [CONTRIBUTING.md](CONTRIBUTING.md) first. To report a vulnerability, see [SECURITY.md](SECURITY.md).

## Support the project

RocketQ's SDK is free and open source. If it saves you time, consider [sponsoring its development](https://github.com/sponsors/AvdLee).

## License

MIT, see [LICENSE](LICENSE).
