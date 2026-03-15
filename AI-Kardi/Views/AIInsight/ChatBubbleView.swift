import SwiftUI

struct ChatBubbleView: View {

    let message: ChatMessage

    private var isUser: Bool { message.role == "user" }

    /// 顯示用的內容：AI 訊息移除 [SUGGESTIONS] 區塊
    private var displayContent: String {
        if isUser { return message.content }
        if !message.suggestedQuestions.isEmpty { return message.content }
        return AIChatView.parseSuggestions(from: message.content).content
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            if isUser { Spacer(minLength: 48) }

            VStack(alignment: isUser ? .trailing : .leading, spacing: 4) {
                if isUser {
                    VStack(alignment: .trailing, spacing: 6) {
                        // 使用者附加的圖片
                        if let imageData = message.imageData,
                           let uiImage = UIImage(data: imageData) {
                            Image(uiImage: uiImage)
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: 200, maxHeight: 200)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }

                        if !message.content.isEmpty {
                            Text(message.content)
                                .foregroundStyle(.white)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 16))
                } else {
                    SimpleMarkdownView(text: displayContent)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color(.systemGray6), in: RoundedRectangle(cornerRadius: 16))
                }

                Text(message.createdAt.formatted(date: .omitted, time: .shortened))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            if !isUser { Spacer(minLength: 48) }
        }
    }
}
