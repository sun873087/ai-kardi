import Foundation
import SwiftData

@Model
final class ChatMessage {
    var id: UUID = UUID()
    var role: String = "user"
    var content: String = ""
    var provider: String = ""
    var suggestedQuestions: String = ""
    @Attribute(.externalStorage) var imageData: Data?
    var createdAt: Date = Date()

    init(
        id: UUID = UUID(),
        role: String,
        content: String,
        provider: String = "",
        suggestedQuestions: String = "",
        imageData: Data? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.role = role
        self.content = content
        self.provider = provider
        self.suggestedQuestions = suggestedQuestions
        self.imageData = imageData
        self.createdAt = createdAt
    }

    /// 解析建議問題（以 `|` 分隔儲存）
    var parsedSuggestions: [String] {
        guard !suggestedQuestions.isEmpty else { return [] }
        return suggestedQuestions.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }
}
