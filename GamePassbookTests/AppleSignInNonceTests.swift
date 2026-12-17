import Testing
@testable import GamePassbook

struct AppleSignInNonceTests {
    @Test func nonceHasRequestedLengthAndAllowedCharacters() {
        let allowed = Set("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        let nonce = AppleSignInNonce.make(length: 32)
        #expect(nonce.count == 32)
        #expect(nonce.allSatisfy(allowed.contains))
    }

    @Test func noncesAreDifferentEachTime() {
        #expect(AppleSignInNonce.make() != AppleSignInNonce.make())
    }

    @Test func sha256MatchesKnownDigest() {
        #expect(AppleSignInNonce.sha256("abc") == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    }
}
