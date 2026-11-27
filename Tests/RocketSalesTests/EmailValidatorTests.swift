import Testing
@testable import RocketSales

@Suite(.serialized)
struct EmailValidatorTests {
  @Test func normalizationTrimsAndLowercases() {
    #expect(EmailValidator.normalized("  User@Example.COM ") == "user@example.com")
  }

  @Test func acceptsSimpleValidEmail() {
    #expect(EmailValidator.isValid("user@example.com"))
  }

  @Test func rejectsMultipleAtSigns() {
    #expect(!EmailValidator.isValid("a@@b.com"))
    #expect(!EmailValidator.isValid("a@b@c.com"))
  }

  @Test func rejectsMissingDomainDot() {
    #expect(!EmailValidator.isValid("user@example"))
  }

  @Test func rejectsTooLongEmail() {
    let local = String(repeating: "a", count: 245)
    #expect(!EmailValidator.isValid("\(local)@example.com"))
  }
}