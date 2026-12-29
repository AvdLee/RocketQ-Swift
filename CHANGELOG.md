# Changelog

All notable changes to the RocketQ Swift SDK are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [1.1.1] - 2026-12-29

### Fixed

- On macOS, collecting an email address could show a login password prompt for the `app.rocketq.sdk` Keychain item. The
  SDK no longer reads the legacy file-based Keychain. An install that only has its random device ID there (written by
  1.0.0, or by 1.0.1 without a Keychain entitlement) gets a new ID.

## [1.1.0] - 2026-12-28

### Added

- `collect(email:consentText:source:)` takes an optional `source`: where in your app you asked for the address, for
  example `onboarding`, `settings` or `paywall`. RocketQ shows how many addresses each place collects.
- Sign-ups and signals now include your app's version (`CFBundleShortVersionString`).

### Changed

- The privacy manifest declares product interaction data (signals and the `source` of a sign-up). Add it to your App
  Store privacy label.

## [1.0.2] - 2026-12-07

### Fixed

- On macOS, apps without a Keychain entitlement (for example development builds without a provisioning profile) no
  longer fall back to the legacy file-based Keychain, which asked for the login password after every code signature
  change. The random device ID is kept in `UserDefaults` instead, and moves into the data protection Keychain as soon as
  the app has the entitlement.

### Changed

- The privacy manifest declares the `UserDefaults` required-reason API (`CA92.1`).
- Without a Keychain entitlement, the device ID no longer survives an app reinstall, because `UserDefaults` is removed
  with the app.

## [1.0.1] - 2026-12-03

### Fixed

- On macOS, the random device ID now lives in the data protection Keychain. The legacy file-based Keychain could ask
  the user for their login password when the app's code signature changed (for example between debug builds or after an
  update), which was unexpected for customers of apps using the SDK.

### Changed

- Existing macOS installs migrate the device ID from the legacy Keychain without prompting, so the backend keeps seeing
  the same device. If macOS would need a password to read the old item, the SDK generates a new ID instead.
- Builds without a Keychain entitlement (unsigned or ad-hoc signed) fall back to the legacy Keychain, as before.
- iOS, tvOS, watchOS, and visionOS behave as before.

## [1.0.0] - 2026-12-03

First public release of the RocketQ Swift SDK.

- Collect a customer's email with explicit consent, store it on their RevenueCat profile, and register a double opt-in
  signup with RocketQ.
- Retry undelivered signups on the next launch; send in-app signals for lifecycle triggers.
- No dependencies, no IDFA/IDFV/ATT. Ships a privacy manifest.
- Supports iOS 15, macOS 12, tvOS 15, watchOS 9, visionOS 1.

[Unreleased]: https://github.com/AvdLee/RocketQ-Swift/compare/1.1.1...HEAD
[1.1.1]: https://github.com/AvdLee/RocketQ-Swift/compare/1.1.0...1.1.1
[1.1.0]: https://github.com/AvdLee/RocketQ-Swift/compare/1.0.2...1.1.0
[1.0.2]: https://github.com/AvdLee/RocketQ-Swift/compare/1.0.1...1.0.2
[1.0.1]: https://github.com/AvdLee/RocketQ-Swift/compare/1.0.0...1.0.1
[1.0.0]: https://github.com/AvdLee/RocketQ-Swift/releases/tag/1.0.0
