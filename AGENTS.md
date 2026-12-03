# RocketQ Swift SDK: agent instructions

RocketQ is a Swift package that collects a customer's email address in an iOS/macOS/tvOS/watchOS/visionOS app, stores it
on their RevenueCat profile, and registers a double opt-in signup with the RocketQ backend ([rocketq.app](https://rocketq.app)).
Read `.github/copilot-instructions.md` for the product concept and architecture.

## Before you finish any task

Run these in order and fix everything they report. Do not hand work back with failing checks.

1. `Scripts/lint.sh --fix`: applies `swift format` and SwiftLint autocorrections, then verifies both. CI runs `Scripts/lint.sh` without `--fix` and fails on any finding.
2. `swift test`: the full suite takes about two seconds. During development, narrow it with `swift test --filter <SuiteOrTestName>`.
3. If you touched anything under `#if canImport(UIKit)` or added platform-specific code, also run `xcodebuild build -scheme RocketQ -destination 'generic/platform=iOS'`.

Requirements: Swift 6.4 toolchain (ships `swift format`) and SwiftLint (`brew install swiftlint`).
Code is indented with **tabs** (`.swift-format`, `.editorconfig`); `Scripts/lint.sh --fix` converts anything else. Config lives in `.swift-format` and `.swiftlint.yml`. Do not disable rules inline without a comment explaining why.

## Conventions

- **Swift 6 language mode**, strict concurrency. No `@unchecked Sendable`, `nonisolated(unsafe)`, or `@preconcurrency` without a comment documenting the safety invariant. Shared mutable state goes in an `actor` or the `Locked` wrapper (`Sources/RocketQ/Support/Locked.swift`).
- **Zero dependencies.** RocketQ must not import RevenueCat or any third-party package; the host app passes closures through `RevenueCatLink`.
- **Documentation:** every `public` declaration needs a `///` comment (enforced by SwiftLint `missing_docs`). Document non-obvious internal types too, especially the *why*.
- **One concept per file**, grouped by folder: `Public/` (API surface), `Networking/`, `Delivery/`, `Support/`. Keep files small.
- **Never log or expose email addresses** or other personal data. No IDFA, IDFV, or ATT.
- **Deployment targets:** iOS 15, macOS 12, tvOS 15, watchOS 9, visionOS 1. Gate newer APIs with `#available`; do not raise the minimums without discussion.
- **Changelog:** every user-visible change (fix, feature, behaviour or platform change) needs an entry in `CHANGELOG.md` under `## [Unreleased]`, in the same change. Use the Keep a Changelog headings (`Added`, `Changed`, `Fixed`, `Removed`). Internal-only changes (tests, CI, refactors) do not need one.
- **Public API changes** are source-breaking for customers: avoid them, and update `README.md` when behaviour changes.

## Tests

- Use **Swift Testing** (`import Testing`, `@Suite`, `@Test`, `#expect`, `#require`), not XCTest. Prefer parameterized tests (`arguments:`) over copy-pasted cases.
- Tests run **in parallel**. Isolate state instead of reaching for `.serialized`: register a stub per test with `StubURLProtocol.register` (unique host), inject `SleepRecorder` and `TestClock`, and use a temporary storage directory.
- The only serialized tests are those that touch the `RocketQ.shared` singleton; they live under `SharedInstanceTests`.
- Wait for outcomes with `waitUntil { ... }`, never with fixed sleeps. Use `settle()` only to assert that nothing happens.
- Test helpers live in `Tests/RocketQTests/Support/`.

## README banner

`README.md` shows `.github/banner/banner-light.png` and `banner-dark.png` (1280x640 at 2x, picked by `prefers-color-scheme`). Only the rendered PNGs live in this repo. The source (HTML, Inter Display font, website and dashboard screenshots) and the render script live in the RocketQ repository, which is normally checked out next to this one at `../RocketQ`:

- If `../RocketQ` exists and the banner needs to change (copy, look, or a refreshed screenshot), edit `../RocketQ/scripts/readme-banner/banner.html` and run `../RocketQ/scripts/readme-banner/render.sh sdk`. It writes both PNGs into `.github/banner/` here by default.
- Retake the dashboard shots first (`npm run site:product-shots` in `../RocketQ`) when the dashboard changed, and pass `--refresh-website` to `render.sh` to retake the website pictures from rocketq.app.
- Commit the changed PNGs here and the source changes in the RocketQ repository. Keep each PNG under 1 MB.
- If `../RocketQ` does not exist, do not recreate the banner by hand. Ask the user for the checkout.

## Releasing

Rename `## [Unreleased]` in `CHANGELOG.md` to the new version and date (and add a fresh empty `[Unreleased]` section plus the compare links at the bottom), bump `SDKVersion.version` in `Sources/RocketQ/Support/SDKVersion.swift`, then tag the same version and create a GitHub release with the changelog entry as notes. The README install snippet and the AI-agent prompt reference the latest version.
