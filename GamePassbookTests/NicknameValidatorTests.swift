import Testing
@testable import GamePassbook

struct NicknameValidatorTests {
    @Test func trimsSurroundingWhitespace() {
        #expect(NicknameValidator.validate("  小明  ") == .success("小明"))
    }

    @Test func acceptsLengthBoundaries() {
        #expect(NicknameValidator.validate("ab") == .success("ab"))
        #expect(NicknameValidator.validate(String(repeating: "遊", count: 20)) == .success(String(repeating: "遊", count: 20)))
    }

    @Test func rejectsTooShort() {
        #expect(NicknameValidator.validate("") == .failure(.tooShort))
        #expect(NicknameValidator.validate("   a  ") == .failure(.tooShort))
    }

    @Test func rejectsTooLong() {
        #expect(NicknameValidator.validate(String(repeating: "a", count: 21)) == .failure(.tooLong))
    }

    @Test func countsEmojiAsOneCharacter() {
        #expect(NicknameValidator.validate("🎮🎮") == .success("🎮🎮"))
    }

    @Test func rejectsLineBreaksInside() {
        #expect(NicknameValidator.validate("Game\nPlayer") == .failure(.invalidCharacters))
    }

    @Test func defaultNicknameIsValidAndHasNoPersonalName() {
        let name = NicknameValidator.defaultNickname(number: 4821)
        #expect(name.hasSuffix(" 4821"))
        #expect(NicknameValidator.validate(name) == .success(name))
    }
}
