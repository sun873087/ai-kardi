import Foundation
import Observation

// MARK: - Parsing Stage

enum ParsingStage: Equatable {
    case idle
    case enhancingImage(page: Int, total: Int)
    case runningOCR(page: Int, total: Int)
    case ocrComplete
    case sendingToLLM(page: Int, total: Int)
    case completed
    case failed(String)
}

// MARK: - Report Parsing Pipeline

@Observable
final class ReportParsingPipeline {

    var stage: ParsingStage = .idle
    var ocrResults: [OCRResult] = []
    var parsedReport: ParsedReport?

    // MARK: - Parse Images (Two-Stage Pipeline)

    /// 二階段解析：OCR → LLM Vision。
    func parseImages(
        _ imageDatas: [Data],
        using service: LLMServiceProtocol,
        model: String?
    ) async throws -> ParsedReport {
        ocrResults = []
        parsedReport = nil
        let total = imageDatas.count

        // Stage 1: Image Enhancement + OCR
        for (index, imageData) in imageDatas.enumerated() {
            let page = index + 1

            stage = .enhancingImage(page: page, total: total)
            let enhancedData = ImageEnhancementService.enhanceForOCR(imageData)

            stage = .runningOCR(page: page, total: total)
            let ocrResult = try await VisionOCRService.recognizeText(from: enhancedData)
            ocrResults.append(ocrResult)
        }

        stage = .ocrComplete

        // Stage 2: LLM Vision with OCR context
        var allItems: [ParsedHealthItem] = []
        var hospitalName = "未知"
        var reportDateStr = ""

        for (index, imageData) in imageDatas.enumerated() {
            let page = index + 1
            stage = .sendingToLLM(page: page, total: total)

            let ocrResult = ocrResults[index]
            let parsed: ParsedReport

            do {
                parsed = try await sendVisionRequest(
                    imageData: imageData,
                    ocrResult: ocrResult,
                    page: page,
                    total: total,
                    using: service,
                    model: model
                )
            } catch {
                // 降級：只傳 OCR 文字（不傳圖片）
                if !ocrResult.isEmpty {
                    parsed = try await sendTextOnlyFallback(
                        ocrText: ocrResult.fullText,
                        using: service,
                        model: model
                    )
                } else {
                    throw error
                }
            }

            if hospitalName == "未知", parsed.safeHospitalName != "未知" {
                hospitalName = parsed.safeHospitalName
            }
            if reportDateStr.isEmpty, !parsed.safeReportDate.isEmpty {
                reportDateStr = parsed.safeReportDate
            }
            allItems.append(contentsOf: parsed.safeItems)
        }

        let result = ParsedReport(
            hospitalName: hospitalName,
            reportDate: reportDateStr.isEmpty ? nil : reportDateStr,
            items: allItems.isEmpty ? nil : allItems
        )
        parsedReport = result
        stage = .completed
        return result
    }

    // MARK: - Parse Text (Skip OCR)

    /// 純文字解析：跳過 OCR 階段，直接送 LLM。
    func parseText(
        _ text: String,
        using service: LLMServiceProtocol,
        model: String?
    ) async throws -> ParsedReport {
        ocrResults = []
        parsedReport = nil
        stage = .sendingToLLM(page: 1, total: 1)

        let systemMessage = LLMChatMessage(
            role: .system,
            text: HealthReportParsingPrompt.buildPrompt()
        )
        let userMessage = LLMChatMessage(
            role: .user,
            text: String(localized: "請解析以下健康檢查報告內容：") + "\n\n\(text)"
        )
        let request = LLMRequest(
            messages: [systemMessage, userMessage],
            model: model,
            temperature: 0.1,
            responseFormat: .json
        )

        let response = try await service.sendRequest(request)
        let result = try cleanAndDecode(response.content)
        parsedReport = result
        stage = .completed
        return result
    }

    // MARK: - Reset

    func reset() {
        stage = .idle
        ocrResults = []
        parsedReport = nil
    }

    // MARK: - Private Helpers

    /// 送出圖片 + OCR 文字給 LLM Vision API。
    private func sendVisionRequest(
        imageData: Data,
        ocrResult: OCRResult,
        page: Int,
        total: Int,
        using service: LLMServiceProtocol,
        model: String?
    ) async throws -> ParsedReport {
        let processedData = ImageProcessingService.processForLLM(imageData) ?? imageData

        // 根據 OCR 結果建立 prompt
        let prompt: String
        if ocrResult.isEmpty {
            prompt = HealthReportParsingPrompt.buildPrompt()
        } else {
            prompt = HealthReportParsingPrompt.buildPromptWithOCR(
                ocrText: ocrResult.fullText,
                confidence: ocrResult.averageConfidence
            )
        }

        let systemMessage = LLMChatMessage(role: .system, text: prompt)
        let userMessage = LLMChatMessage(
            role: .user,
            content: [
                .text(String(localized: "請解析這張健康檢查報告圖片（第 \(page) 頁，共 \(total) 頁）。")),
                .imageData(processedData, mimeType: "image/jpeg"),
            ]
        )
        let request = LLMRequest(
            messages: [systemMessage, userMessage],
            model: model,
            temperature: 0.1,
            responseFormat: .json
        )

        let response = try await service.sendVisionRequest(request)
        return try cleanAndDecode(response.content)
    }

    /// 降級：只傳 OCR 文字，不傳圖片。
    private func sendTextOnlyFallback(
        ocrText: String,
        using service: LLMServiceProtocol,
        model: String?
    ) async throws -> ParsedReport {
        let systemMessage = LLMChatMessage(
            role: .system,
            text: HealthReportParsingPrompt.buildPrompt()
        )
        let userMessage = LLMChatMessage(
            role: .user,
            text: String(localized: "以下是透過 OCR 從健檢報告圖片中擷取的文字，請解析：") + "\n\n\(ocrText)"
        )
        let request = LLMRequest(
            messages: [systemMessage, userMessage],
            model: model,
            temperature: 0.1,
            responseFormat: .json
        )

        let response = try await service.sendRequest(request)
        return try cleanAndDecode(response.content)
    }

    /// 清理 LLM 回傳的 JSON（去除 markdown 包裹）並解碼為 ParsedReport。
    func cleanAndDecode(_ raw: String) throws -> ParsedReport {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("```") {
            cleaned = cleaned
                .replacingOccurrences(of: "```json", with: "")
                .replacingOccurrences(of: "```", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard let data = cleaned.data(using: .utf8) else {
            throw LLMError.invalidResponse("無法解碼回應內容。")
        }
        return try JSONDecoder().decode(ParsedReport.self, from: data)
    }
}
