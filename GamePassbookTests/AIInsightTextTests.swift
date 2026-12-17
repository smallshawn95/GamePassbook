import Testing
@testable import GamePassbook

struct AIInsightTextTests {
    @Test func boldLinesBecomeTitles() {
        let lines = AIInsightText.lines(of: "**消費概況**\n你收藏了 3 款遊戲。\n\n**建議**\n等特賣再買。")
        #expect(lines == [.title("消費概況"), .paragraph("你收藏了 3 款遊戲。"), .title("建議"), .paragraph("等特賣再買。")])
    }

    @Test func unfinishedTitleWhileStreaming() {
        #expect(AIInsightText.lines(of: "**消費") == [.title("消費")])
        #expect(AIInsightText.lines(of: "**").isEmpty)
    }

    @Test func boldAtStartOfParagraphStaysParagraph() {
        #expect(AIInsightText.lines(of: "**Hades** is your best value.") == [.paragraph("**Hades** is your best value.")])
    }

    @Test func plainTextRemovesAsterisks() {
        #expect(AIInsightText.plainText("**建議**\n多玩 **Hades**") == "建議\n多玩 Hades")
    }
}
