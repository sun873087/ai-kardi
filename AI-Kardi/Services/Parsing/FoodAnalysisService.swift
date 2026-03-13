import Foundation
import Observation

// MARK: - Food Analysis Error

enum FoodAnalysisError: LocalizedError {
    case invalidImageData
    case analysisFailed(String)
    case invalidJSON(String)

    var errorDescription: String? {
        switch self {
        case .invalidImageData:
            String(localized: "無效的食物圖片資料。")
        case .analysisFailed(let detail):
            String(localized: "食物分析失敗：\(detail)")
        case .invalidJSON(let detail):
            String(localized: "JSON 解析錯誤：\(detail)")
        }
    }
}

// MARK: - Food Analysis Service

@Observable
final class FoodAnalysisService {

    // MARK: Properties

    var isAnalyzing = false
    var error: Error?

    private let maxRetries = 2

    // MARK: - Analyze Food

    func analyzeFood(
        imageData: Data,
        using service: LLMServiceProtocol,
        model: String? = nil
    ) async throws -> FoodAnalysisResult {
        isAnalyzing = true
        error = nil

        defer { isAnalyzing = false }

        guard !imageData.isEmpty else {
            let err = FoodAnalysisError.invalidImageData
            error = err
            throw err
        }

        var lastError: Error?

        for attempt in 0...maxRetries {
            do {
                let request = buildRequest(imageData: imageData, model: model)
                let response = try await service.sendVisionRequest(request)
                let result = try parseResponse(response.content)
                return result
            } catch {
                lastError = error
                if attempt < maxRetries {
                    try? await Task.sleep(for: .seconds(1))
                }
            }
        }

        let finalError = lastError ?? FoodAnalysisError.analysisFailed("已達最大重試次數。")
        self.error = finalError
        throw finalError
    }

    // MARK: - Private Helpers

    private func buildRequest(imageData: Data, model: String? = nil) -> LLMRequest {
        let systemMessage = LLMChatMessage(
            role: .system,
            text: FoodAnalysisPrompt.buildPrompt()
        )

        let userMessage = LLMChatMessage(
            role: .user,
            content: [
                .text(String(localized: "請分析這張食物照片的營養資訊。")),
                .imageData(imageData, mimeType: "image/jpeg")
            ]
        )

        return LLMRequest(
            messages: [systemMessage, userMessage],
            model: model,
            temperature: 0.3,
            responseFormat: .json
        )
    }

    private func parseResponse(_ content: String) throws -> FoodAnalysisResult {
        var jsonString = content.trimmingCharacters(in: .whitespacesAndNewlines)
        if jsonString.hasPrefix("```json") {
            jsonString = String(jsonString.dropFirst(7))
        } else if jsonString.hasPrefix("```") {
            jsonString = String(jsonString.dropFirst(3))
        }
        if jsonString.hasSuffix("```") {
            jsonString = String(jsonString.dropLast(3))
        }
        jsonString = jsonString.trimmingCharacters(in: .whitespacesAndNewlines)

        guard let data = jsonString.data(using: .utf8) else {
            throw FoodAnalysisError.invalidJSON("無法將回應轉換為 UTF-8 資料。")
        }

        do {
            return try JSONDecoder().decode(FoodAnalysisResult.self, from: data)
        } catch {
            throw FoodAnalysisError.invalidJSON(error.localizedDescription)
        }
    }
}
