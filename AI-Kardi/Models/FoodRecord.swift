import SwiftData
import Foundation

@Model
class FoodRecord {
    var id: UUID = UUID()
    @Attribute(.externalStorage) var imageData: Data?
    var analysisResult: String = ""
    var estimatedCalories: Double?
    var suggestions: String = ""
    var analysisJSON: Data?
    var createdAt: Date = Date()

    init(
        id: UUID = UUID(),
        imageData: Data? = nil,
        analysisResult: String = "",
        estimatedCalories: Double? = nil,
        suggestions: String = "",
        analysisJSON: Data? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.imageData = imageData
        self.analysisResult = analysisResult
        self.estimatedCalories = estimatedCalories
        self.suggestions = suggestions
        self.analysisJSON = analysisJSON
        self.createdAt = createdAt
    }

    /// 解碼完整的分析結果
    var decodedResult: FoodAnalysisResult? {
        guard let data = analysisJSON else { return nil }
        return try? JSONDecoder().decode(FoodAnalysisResult.self, from: data)
    }
}
