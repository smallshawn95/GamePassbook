import Testing
@testable import GamePassbook

struct InviteCodeTests {
    @Test func acceptsValidCode() {
        #expect(InviteCode.normalize("CLUB42") == "CLUB42")
    }

    @Test func uppercasesAndStripsSpacesAndDashes() {
        #expect(InviteCode.normalize(" club-42 ") == "CLUB42")
        #expect(InviteCode.normalize("drm 304") == "DRM304")
    }

    @Test func rejectsWrongLength() {
        #expect(InviteCode.normalize("ABC") == nil)
        #expect(InviteCode.normalize("ABCDEFG") == nil)
        #expect(InviteCode.normalize("") == nil)
    }

    @Test func rejectsSymbolsAndNonASCII() {
        #expect(InviteCode.normalize("ABC#12") == nil)
        #expect(InviteCode.normalize("宿舍三零四號") == nil)
    }

    @Test func acceptsDigitsLikeZeroInExistingCodes() {
        #expect(InviteCode.normalize("DRM304") == "DRM304")
    }

    @Test func generatedCodesAreValid() {
        for _ in 0..<50 {
            let code = MockLeaderboardService.makeInviteCode()
            #expect(InviteCode.normalize(code) == code)
        }
    }

    @Test func groupNameIsTrimmedAndLimited() {
        #expect(InviteCode.normalizeGroupName("  宿舍 304 ") == "宿舍 304")
        #expect(InviteCode.normalizeGroupName("   ") == nil)
        #expect(InviteCode.normalizeGroupName(String(repeating: "a", count: 31)) == nil)
        #expect(InviteCode.normalizeGroupName("a\nb") == nil)
    }
}
