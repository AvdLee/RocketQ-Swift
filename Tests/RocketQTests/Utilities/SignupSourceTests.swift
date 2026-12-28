import Testing

@testable import RocketQ

@Suite("SignupSource")
struct SignupSourceTests {
	@Test("Short names are kept", arguments: ["onboarding", "Settings", "paywall_2", "home.banner", "v2:import-sheet"])
	func keptNames(name: String) {
		#expect(SignupSource.cleaned(name) == name)
	}

	@Test(
		"Anything that is not a short name is dropped",
		arguments: [
			"", "   ", "user@example.com", "Settings screen", "_leading", "caf\u{E9}",
			String(repeating: "a", count: 41),
		])
	func droppedNames(name: String) {
		#expect(SignupSource.cleaned(name) == nil)
	}
}
