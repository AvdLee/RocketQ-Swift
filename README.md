<picture>
	<source media="(prefers-color-scheme: dark)" srcset=".github/banner/banner-dark.png">
	<source media="(prefers-color-scheme: light)" srcset=".github/banner/banner-light.png">
	<img alt="RocketQ Swift SDK: lifecycle emails for your app, at the right time. Shows the rocketq.app website and the RocketQ dashboard." src=".github/banner/banner-light.png">
</picture>

# RocketQ Swift SDK

[![Swift](https://img.shields.io/badge/Swift-6.4-orange.svg)](https://www.swift.org)
[![Platforms](https://img.shields.io/badge/Platforms-iOS%2015%20%7C%20macOS%2012%20%7C%20tvOS%2015%20%7C%20watchOS%209%20%7C%20visionOS%201-blue.svg)](Package.swift)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

[RocketQ](https://rocketq.app) turns subscription lifecycle events into email. This Swift package collects the email address a customer enters in your app, stores it in RevenueCat, and registers a double opt-in signup with the RocketQ backend. Only confirmed addresses receive lifecycle email.

The SDK is open source under the MIT license. Sending lifecycle email requires a [RocketQ](https://rocketq.app) account, which provides your public API key.

## Requirements

- Swift 6.4 or later (Xcode with the Swift 6.4 toolchain)
- iOS 15, macOS 12, tvOS 15, watchOS 9, or visionOS 1 and later
- [RevenueCat](https://www.revenuecat.com) configured in your app

## Quick start

The fastest way to set up RocketQ is with the [RocketQ agent skill](https://github.com/AvdLee/RocketQ-Agent-Skill). It teaches your coding agent to add this package, configure it after `Purchases.configure`, collect the email address after your sign-up form, and validate the result in a Debug build. It can also improve your email sign-up form and operate RocketQ through its MCP server.

1. **Install the skill.** For any tool that supports the skills CLI:

   ```bash
   npx skills@latest add https://github.com/AvdLee/RocketQ-Agent-Skill.git --skill rocketq
   ```

   The [skill's README](https://github.com/AvdLee/RocketQ-Agent-Skill#install) has install steps for Claude Code, Cursor, and Codex too.

2. **Paste the setup prompt into your agent.** RocketQ onboarding gives you a prompt with your app name, public key, and package version filled in. Without it, use this one and replace the key:

   ```text
   Use the RocketQ agent skill to add the Swift package https://github.com/AvdLee/RocketQ-Swift (from 1.1.0) to my iOS app.
   Configure it with my RocketQ public key rq_pub_... after Purchases.configure, and call RocketQ.shared.collect(email:consentText:)
   when the user submits the optional email field on onboarding, with consent copy like "Email me about my account and trial"
   and source "onboarding". Pass the exact line the field shows as consentText.
   Do not require email to use the app.
   ```

The agent shows you what it changes. If your app has no email field, it tells you instead of inventing one.

## Manual setup

Prefer to wire it up yourself? Add the package in Xcode (**File → Add Package Dependencies**) or in your `Package.swift`:

```swift
.package(url: "https://github.com/AvdLee/RocketQ-Swift", from: "1.1.0")
```

Then configure RocketQ once and call `collect` after the customer opts in:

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

// The line your sign-up form shows under the email field
let consentText = String(localized: "Email me about my account and trial")

// After the customer opts in
RocketQ.shared.collect(
    email: email,
    consentText: consentText,
    source: "onboarding"
)
```

`source` is optional and says where you asked, for example `onboarding`, `settings` or `paywall`, so you can see which screens collect addresses. Use a fixed name of at most 40 letters, numbers, `_`, `-`, `.` or `:`. Never put personal data in it.

UIKit: call `RocketQ.configure` from `application(_:didFinishLaunchingWithOptions:)` after RevenueCat is configured.

## How double opt-in works

1. Your app calls `collect(email:consentText:source:)`.
2. The SDK sends the email to RevenueCat (`setEmail`) and sends a signup to RocketQ. If that fails, the signup stays on disk and is retried.
3. RocketQ emails a confirmation link to that address.
4. Only after the customer confirms do they receive lifecycle email from your sequences.

## Why pass the consent text

It is your proof of what a person said yes to. The GDPR asks you to be able to show that someone consented, and a date alone does not say what they agreed to. With the line, you can answer "why am I getting this?" with the words that person saw.

RocketQ keeps it with the address, when you asked and when the person confirmed. You see it on the contact's page and in their data download. It does not decide what is sent. [More about what happens to it](https://rocketq.app/docs/email-collecting#why-rocketq-keeps-the-consent-text).

Pass the same string your form shows, in the language the person saw. RocketQ cannot see your screen, so it keeps exactly what your app sends. The argument is optional, but without it your record has no wording.

## Signals

Post in-app events for experiment timing and future lifecycle triggers:

```swift
RocketQ.shared.signal("first_compress_complete", properties: ["codec": "hevc"])
```

The SDK posts no foreground or background events. RocketQ reads when a customer last opened the app from RevenueCat (`last_seen_at`), so it works for every app without extra requests.

Signals use the same public API key, idempotency header, and rate limits. They are sent immediately and retried a few times on failure, but they never send email by themselves. Unlike sign-ups, signals are not persisted, so a signal that is still being retried when the app is terminated is lost.

## Consent and privacy

The SDK sends:

| Field | Purpose |
| --- | --- |
| Email and the `consentText` you pass | Double opt-in, lifecycle email, and proof of what the customer agreed to |
| RevenueCat `app_user_id` | Tie signup to the subscription customer |
| Random device ID (Keychain) | Deduplication and abuse resistance. Keychain items usually survive a reinstall. On macOS builds without a Keychain entitlement it is kept in `UserDefaults` instead, and does not survive a reinstall |
| Debug / release flag | Environment separation |
| Your app's bundle ID, platform, and SDK version | Server-side key checks and diagnostics |
| Your app's version | Seeing which releases collect addresses and send signals |
| The `source` you pass to `collect` | Seeing where in your app addresses are collected |
| Signal name, properties, and timestamps | Only when you call `signal(_:properties:)`. Never put personal data in properties |

We do **not** use IDFA, IDFV, or ATT, and the SDK does not track users across apps or websites.

Until delivered, the pending email is stored in the app's `Application Support/RocketQ/` folder. It is encrypted until the first unlock after boot (iOS, tvOS, watchOS, visionOS) and excluded from device backups. The SDK never writes email addresses to the log.

**Consent guidance:** show a clear line that the address is for emails about their account and trial. Never require email to use the app.

### Your responsibilities as the app developer

RocketQ is a tool; you decide what is collected and why. Before you ship:

- Declare the collected data in your App Store privacy label: email address, user ID, device ID, and product interaction (signals and the `source` of a sign-up), linked to the user and not used for tracking. The SDK ships a [privacy manifest](Sources/RocketQ/PrivacyInfo.xcprivacy) that Xcode merges into your app's privacy report.
- Mention RocketQ and RevenueCat as processors of customer data in your privacy policy.
- Only call `collect` after an explicit opt-in, and word the consent text so it reflects what you send. Regulations such as GDPR and ePrivacy require this.
- Plan for deletion and unsubscribe requests: the SDK has no API for them, so handle them through the RocketQ dashboard.

This is not legal advice. Check your own obligations with a qualified professional.

## Debugging

- Use `RocketQ.configure(apiKey:logLevel: .debug)` for verbose `os.Logger` output.
- Invalid API keys (must start with `rq_pub_`) disable the SDK without crashing.
- The SDK keeps one signup: your most recent email. If it could not be delivered, it persists under Application Support `RocketQ/` and is retried on the next app launch and on the next `collect`. A newer email replaces an undelivered older one.

## Security model

- Ship the **public** write-only key (`rq_pub_...`) in the app binary.
- RocketQ enforces rate limits server-side and checks the bundle ID your app reports. The bundle ID check deters casual misuse; it cannot stop someone who copies your key and spoofs the header, which is why the key can only write signups that still need double opt-in.
- Rotate compromised keys in the RocketQ dashboard.

## FAQ

**Do I need this if I only use RevenueCat email?**  
RocketQ adds double opt-in and connects your in-app email capture to lifecycle sequences.

**Why `RevenueCatLink` instead of a RevenueCat dependency?**  
SwiftPM rejects an app that links both `purchases-ios` and `purchases-ios-spm`. RocketQ imports neither, so it works with whichever one your app uses.

**What if RevenueCat is not configured yet?**  
`collect` logs an error and skips the signup until `Purchases.configure` has run.

## Contributing

Contributions are welcome. Please read [CONTRIBUTING.md](CONTRIBUTING.md) first. To report a vulnerability, see [SECURITY.md](SECURITY.md).

## License

MIT, see [LICENSE](LICENSE).

RocketQ is an independent project and is not affiliated with or endorsed by RevenueCat or Apple. RevenueCat, Apple, iOS, and the other names mentioned are trademarks of their respective owners.
