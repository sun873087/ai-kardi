import SwiftUI
import SwiftData
import Observation

@Observable
final class FoodAnalysisViewModel {

    // MARK: - Properties

    var capturedImageData: Data?
    var analysisResult: FoodAnalysisResult?
    var isAnalyzing: Bool = false
    var error: String?

    private let foodAnalysisService = FoodAnalysisService()

    // MARK: - Analyze Food

    func analyzeFood(using service: LLMServiceProtocol) async {
        guard let imageData = capturedImageData else {
            error = "請先拍攝或選擇食物照片。"
            return
        }

        isAnalyzing = true
        error = nil
        analysisResult = nil

        do {
            analysisResult = try await foodAnalysisService.analyzeFood(
                imageData: imageData,
                using: service
            )
        } catch {
            self.error = error.localizedDescription
        }

        isAnalyzing = false
    }

    // MARK: - Save Record

    func saveRecord(modelContext: ModelContext) {
        guard let imageData = capturedImageData,
              let result = analysisResult
        else { return }

        let record = FoodRecord(
            imageData: imageData,
            analysisResult: result.safeMealAssessment,
            estimatedCalories: Double(result.safeTotalCalories),
            suggestions: result.safeSuggestions.joined(separator: "\n")
        )

        modelContext.insert(record)
        try? modelContext.save()

        // Reset state after saving
        capturedImageData = nil
        analysisResult = nil
    }
}
