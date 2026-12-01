---
applyTo: "Tests/**/*.swift"
---

# Reviewing RocketQ tests

- Use Swift Testing (`import Testing`, `@Suite`, `@Test`, `#expect`, `#require`). Flag any XCTest usage.
- Prefer parameterized tests (`@Test(arguments:)`) over near-duplicate test functions.
- Tests run in parallel. Each test must register its own stub with `StubURLProtocol.register` (unique host), use its own temporary storage directory, and inject `SleepRecorder` / `TestClock` instead of real sleeping or the wall clock.
- `.serialized` is only acceptable under `SharedInstanceTests`, for tests that touch the `RocketQ.shared` singleton. Flag it anywhere else.
- Wait for outcomes with `waitUntil { ... }`. Flag fixed `Task.sleep` waits; `settle()` is only for asserting that nothing happens.
- Test names should read as behavior ("A rejected signup leaves the queue"), not as method names.
