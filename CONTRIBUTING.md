# Contributing to the RocketQ Swift SDK

Thanks for helping improve RocketQ! Bug reports, fixes, documentation improvements, and well-scoped features are all welcome.

For questions about the RocketQ service itself, visit [rocketq.app](https://rocketq.app). To report a security issue, follow
[SECURITY.md](SECURITY.md) instead of opening a public issue.

## Before you start

- **Bugs and small fixes:** open a pull request directly.
- **New features or public API changes:** open an issue first so we can agree on the approach. The SDK has no dependencies and a deliberately small API surface, so not every addition will fit.
- Search existing issues and pull requests to avoid duplicates.

## Development setup

You need a Swift 6.4 toolchain (Xcode with Swift 6.4) and [SwiftLint](https://github.com/realm/SwiftLint) (`brew install swiftlint`).

```sh
git clone https://github.com/AvdLee/RocketQ-Swift.git
cd RocketQ-Swift
swift test
```

You can also open `Package.swift` in Xcode.

## Before opening a pull request

Run both commands. CI runs the same checks and fails on any finding.

```sh
Scripts/lint.sh --fix   # applies swift format + SwiftLint autocorrections, then verifies
swift test              # runs the whole suite (about two seconds)
```

If you touched platform-specific code (anything under `#if canImport(UIKit)`), also build for iOS:

```sh
xcodebuild build -scheme RocketQ -destination 'generic/platform=iOS'
```

## Guidelines

- **Indent with tabs.** `Scripts/lint.sh --fix` formats Swift files for you, and `.editorconfig` configures most editors.
- **Keep changes focused.** One concern per pull request, with a clear description of the problem it solves.
- **Add tests.** Use [Swift Testing](https://developer.apple.com/documentation/testing) (`@Test`, `#expect`), not XCTest. Tests run in parallel, so isolate state instead of sharing it; see the helpers in `Tests/RocketQTests/Support/`.
- **Document your code.** Every `public` declaration needs a `///` comment (SwiftLint enforces this). Explain *why* for anything non-obvious.
- **Update the README** when user-facing behavior changes.
- **Keep files small.** One concept per file, placed in the matching folder (`Public/`, `Networking/`, `Delivery/`, `Support/`).
- **Swift 6 strict concurrency.** Do not add `@unchecked Sendable`, `nonisolated(unsafe)`, or `@preconcurrency` without a comment that documents why it is safe.
- **No new dependencies.** RocketQ must not import RevenueCat or any third-party package.
- **Protect privacy.** Never log or transmit more personal data than the README documents. No IDFA, IDFV, or ATT.
- **Mind source compatibility.** Changes to `public` API affect every app using the SDK. Avoid breaking changes; call them out explicitly when unavoidable.

## Using an AI coding agent?

Welcome. [AGENTS.md](AGENTS.md) contains the instructions agents follow in this repository, including running the
format, lint, and test commands above before finishing.

## License

By contributing, you agree that your contributions are licensed under the [MIT License](LICENSE) that covers the project.
