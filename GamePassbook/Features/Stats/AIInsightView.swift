import SwiftUI

/// AI 消費分析：只送出統計摘要（不送完整清單），回覆用串流一段一段顯示。
struct AIInsightView: View {
    let summary: SpendingSummary

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss

    private enum Phase: Equatable {
        case streaming
        case done
        case failed(String)
    }

    @State private var text = ""
    @State private var phase = Phase.streaming
    /// 改變這個值會重新產生分析
    @State private var runID = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    content
                    footer
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
            }
            .navigationTitle("aiInsight.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("common.done") { dismiss() }
                        .accessibilityIdentifier("aiInsight.done")
                }
                ToolbarItemGroup(placement: .bottomBar) {
                    if phase != .streaming {
                        Button("aiInsight.regenerate", systemImage: "arrow.clockwise") { runID += 1 }
                    }
                    Spacer()
                    if phase == .done {
                        ShareLink(item: AIInsightText.plainText(text))
                    }
                }
            }
            .task(id: runID) { await run() }
        }
    }

    private var header: some View {
        Label {
            Text("aiInsight.basedOn \(summary.gameCount)")
        } icon: {
            Image(systemName: "sparkles")
                .foregroundStyle(.tint)
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
    }

    @ViewBuilder
    private var content: some View {
        if case .failed(let message) = phase {
            ContentUnavailableView {
                Label("aiInsight.error.title", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                Button("common.retry") { runID += 1 }
                    .buttonStyle(.borderedProminent)
            }
        } else if text.isEmpty {
            HStack(spacing: 12) {
                ProgressView()
                Text("aiInsight.thinking")
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 24)
            .frame(maxWidth: .infinity)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(AIInsightText.lines(of: text).enumerated()), id: \.offset) { _, line in
                    lineView(line)
                }
            }
            .textSelection(.enabled)
            .accessibilityIdentifier("aiInsight.text")
        }
    }

    @ViewBuilder
    private func lineView(_ line: AIInsightText.Line) -> some View {
        switch line {
        case .title(let title):
            Text(verbatim: title)
                .font(.headline)
                .padding(.top, 4)
        case .paragraph(let paragraph):
            Text(AIInsightText.inlineMarkdown(paragraph))
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 4) {
            if phase == .streaming && !text.isEmpty {
                ProgressView()
                    .controlSize(.small)
            }
            Text(environment.mode == .mock ? "aiInsight.footer.mock" : "aiInsight.footer")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func run() async {
        text = ""
        phase = .streaming
        do {
            for try await chunk in environment.ai.analyzeSpending(summary, language: .current) {
                text += chunk
            }
            phase = text.isEmpty ? .failed(String(localized: "error.aiUnavailable")) : .done
        } catch is CancellationError {
            // 關掉畫面或按「重新產生」
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }
}

/// AI 回覆的文字處理（純函式，不屬於任何 actor，方便測試）
enum AIInsightText {
    enum Line: Equatable {
        case title(String)
        case paragraph(String)
    }

    /// 以 ** 開頭的一行當成段落標題（串流中還沒收到結尾的 ** 也一樣），空行略過
    static func lines(of text: String) -> [Line] {
        text.components(separatedBy: "\n").compactMap { raw in
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { return nil }
            if line.hasPrefix("**") {
                let title = line.trimmingCharacters(in: CharacterSet(charactersIn: "*").union(.whitespaces))
                // 標題後面還接著內文（例如「**概況** 你收藏了…」）時，當成一般段落
                if !line.dropFirst(2).contains("**") || line.hasSuffix("**") {
                    return title.isEmpty ? nil : .title(title)
                }
            }
            return .paragraph(line)
        }
    }

    static func inlineMarkdown(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    }

    /// 分享時拿掉 Markdown 的星號
    static func plainText(_ text: String) -> String {
        text.replacingOccurrences(of: "**", with: "")
    }
}

/// 統計頁上打開 AI 分析的卡片
struct AIInsightCard: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: "sparkles")
                    .font(.title2)
                    .foregroundStyle(.tint)
                    .frame(width: 36)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("aiInsight.card.title")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text("aiInsight.card.subtitle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .padding()
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("stats.aiInsight")
    }
}

#Preview {
    AIInsightView(summary: SpendingSummary.make(from: []))
        .environment(AppEnvironment.mock())
}
