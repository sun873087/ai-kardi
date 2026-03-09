import SwiftUI

/// 簡易 Markdown 渲染元件，支援標題（#~####）、粗體、清單項目
struct SimpleMarkdownView: View {

    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(parseLines().enumerated()), id: \.offset) { _, element in
                renderElement(element)
            }
        }
    }

    // MARK: - Types

    private enum MarkdownElement {
        case heading(level: Int, text: String)
        case bullet(text: String)
        case numberedItem(text: String)
        case paragraph(text: String)
        case blank
    }

    // MARK: - Parsing

    private func parseLines() -> [MarkdownElement] {
        let lines = text.components(separatedBy: "\n")
        var elements: [MarkdownElement] = []

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.isEmpty {
                // 避免連續空行
                if case .blank = elements.last {} else {
                    elements.append(.blank)
                }
            } else if trimmed.hasPrefix("####") {
                let content = trimmed.dropFirst(4).trimmingCharacters(in: .whitespaces)
                elements.append(.heading(level: 4, text: content))
            } else if trimmed.hasPrefix("###") {
                let content = trimmed.dropFirst(3).trimmingCharacters(in: .whitespaces)
                elements.append(.heading(level: 3, text: content))
            } else if trimmed.hasPrefix("##") {
                let content = trimmed.dropFirst(2).trimmingCharacters(in: .whitespaces)
                elements.append(.heading(level: 2, text: content))
            } else if trimmed.hasPrefix("#") {
                let content = trimmed.dropFirst(1).trimmingCharacters(in: .whitespaces)
                elements.append(.heading(level: 1, text: content))
            } else if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
                let content = String(trimmed.dropFirst(2))
                elements.append(.bullet(text: content))
            } else if let match = trimmed.range(of: #"^\d+\.\s+"#, options: .regularExpression) {
                let content = String(trimmed[match.upperBound...])
                let number = trimmed[trimmed.startIndex..<match.upperBound].trimmingCharacters(in: .whitespaces)
                elements.append(.numberedItem(text: "\(number)\(content)"))
            } else {
                elements.append(.paragraph(text: trimmed))
            }
        }

        return elements
    }

    // MARK: - Rendering

    @ViewBuilder
    private func renderElement(_ element: MarkdownElement) -> some View {
        switch element {
        case .heading(let level, let text):
            renderInlineMarkdown(text)
                .font(headingFont(level: level))
                .fontWeight(.bold)
                .padding(.top, level <= 2 ? 8 : 4)

        case .bullet(let text):
            HStack(alignment: .top, spacing: 6) {
                Text("•")
                    .font(.body)
                renderInlineMarkdown(text)
                    .font(.body)
            }
            .padding(.leading, 4)

        case .numberedItem(let text):
            renderInlineMarkdown(text)
                .font(.body)
                .padding(.leading, 4)

        case .paragraph(let text):
            renderInlineMarkdown(text)
                .font(.body)

        case .blank:
            Spacer()
                .frame(height: 4)
        }
    }

    private func renderInlineMarkdown(_ text: String) -> Text {
        if let attributed = try? AttributedString(
            markdown: text,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        ) {
            return Text(attributed)
        }
        return Text(text)
    }

    private func headingFont(level: Int) -> Font {
        switch level {
        case 1: .title2
        case 2: .title3
        case 3: .headline
        default: .subheadline
        }
    }
}

#Preview {
    ScrollView {
        SimpleMarkdownView(text: """
        ### 整體評估
        根據您的健康數據，您的狀況**整體良好**。

        ### 分類建議

        #### 運動與活動量
        - 建議每天步行至少 8,000 步
        - 可以加入瑜伽或伸展運動

        #### 心血管健康
        - 保持規律的體力活動
        - 定期進行心率監測

        ### 警示事項
        1. 請注意血壓變化
        2. 建議三個月後追蹤檢查
        """)
        .padding()
    }
}
