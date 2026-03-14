import SwiftData
import Foundation

enum AIAnalysisType: String, Codable, CaseIterable {
    case reportParsing
    case yearlyComparison
    case healthSuggestion
    case foodAnalysis
    case mealSuggestion
    case cycleAnalysis

    var displayName: String {
        switch self {
        case .reportParsing:
            return String(localized: "報告解析")
        case .yearlyComparison:
            return String(localized: "年度比較")
        case .healthSuggestion:
            return String(localized: "健康建議")
        case .foodAnalysis:
            return String(localized: "飲食分析")
        case .mealSuggestion:
            return String(localized: "餐點建議")
        case .cycleAnalysis:
            return String(localized: "經期分析")
        }
    }
}

@Model
class AIAnalysisRecord {
    var id: UUID = UUID()
    var analysisType: AIAnalysisType = AIAnalysisType.foodAnalysis
    var provider: String = ""
    var prompt: String = ""
    var response: String = ""
    var createdAt: Date = Date()

    init(
        id: UUID = UUID(),
        analysisType: AIAnalysisType,
        provider: String,
        prompt: String,
        response: String = "",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.analysisType = analysisType
        self.provider = provider
        self.prompt = prompt
        self.response = response
        self.createdAt = createdAt
    }
}
