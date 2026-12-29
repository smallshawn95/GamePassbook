import Testing
@testable import GamePassbook

struct EmailSignInFormTests {
    @Test(arguments: [
        ("player@example.com", true),
        ("  player@example.com\n", true),
        ("player@mail.example.com", true),
        ("player", false),
        ("player@example", false),
        ("player@example.", false),
        ("a b@example.com", false),
        ("", false),
    ])
    func checksEmail(email: String, expected: Bool) {
        #expect(EmailSignInForm(email: email, password: "", createsAccount: false).isEmailValid == expected)
    }

    @Test func newAccountsNeedSixCharacterPasswords() {
        #expect(!EmailSignInForm(email: "a@b.co", password: "12345", createsAccount: true).isValid)
        #expect(EmailSignInForm(email: "a@b.co", password: "123456", createsAccount: true).isValid)
    }

    @Test func signingInOnlyNeedsSomePassword() {
        #expect(!EmailSignInForm(email: "a@b.co", password: "", createsAccount: false).isValid)
        #expect(EmailSignInForm(email: "a@b.co", password: "1", createsAccount: false).isValid)
    }

    @Test func credentialUsesTrimmedEmailAndKeepsPassword() {
        let form = EmailSignInForm(email: " a@b.co ", password: " secret ", createsAccount: true)
        guard case let .email(address, password, createsAccount) = form.credential else {
            Issue.record("Expected an email credential")
            return
        }
        #expect(address == "a@b.co")
        #expect(password == " secret ")
        #expect(createsAccount)
    }
}
