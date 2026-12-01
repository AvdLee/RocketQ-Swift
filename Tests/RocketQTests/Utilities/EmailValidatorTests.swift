import Testing

@testable import RocketQ

@Suite("EmailValidator")
struct EmailValidatorTests {
  @Test("Normalization trims whitespace and lowercases")
  func normalizationTrimsAndLowercases() {
    #expect(EmailValidator.normalized("  User@Example.COM \n") == "user@example.com")
  }

  @Test("Accepts structurally valid addresses", arguments: ["user@example.com", "a.b+tag@sub.example.co.uk"])
  func acceptsValidEmails(email: String) {
    #expect(EmailValidator.isValid(email))
  }

  @Test(
    "Rejects structurally invalid addresses",
    arguments: [
      "",
      "plainaddress",
      "a@@b.com",
      "a@b@c.com",
      "@example.com",
      "user@",
      "user@example",
      "user@.example.com",
      "user@example.com.",
    ]
  )
  func rejectsInvalidEmails(email: String) {
    #expect(!EmailValidator.isValid(email))
  }

  @Test("Rejects addresses longer than 254 characters")
  func rejectsTooLongEmail() {
    let local = String(repeating: "a", count: EmailValidator.maxLength - "@example.com".count + 1)
    #expect(!EmailValidator.isValid("\(local)@example.com"))
  }

  @Test("Accepts addresses exactly 254 characters long")
  func acceptsMaxLengthEmail() {
    let local = String(repeating: "a", count: EmailValidator.maxLength - "@example.com".count)
    #expect(EmailValidator.isValid("\(local)@example.com"))
  }
}
