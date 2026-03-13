import Foundation
import Observation

// MARK: - Report Parsing Error

enum ReportParsingError: LocalizedError {
    case invalidImageData
    case parsingFailed(String)
    case invalidJSON(String)

    var errorDescription: String? {
        switch self {
        case .invalidImageData:
            String(localized: "無效的圖片資料。")
        case .parsingFailed(let detail):
            String(localized: "解析失敗：\(detail)")
        case .invalidJSON(let detail):
            String(localized: "JSON 解析錯誤：\(detail)")
        }
    }
}

// MARK: - Report Parsing Service

@Observable
final class ReportParsingService {

    // MARK: Properties

    var isParsing = false
    var progress: Double = 0
    var error: Error?

    private let maxRetries = 2

    // MARK: - Parse Report

    func parseReport(
        imageData: Data,
        using service: LLMServiceProtocol,
        model: String? = nil
    ) async throws -> (hospitalName: String, reportDate: Date?, items: [ParsedHealthItem]) {
        isParsing = true
        progress = 0
        error = nil

        defer {
            isParsing = false
            progress = 1.0
        }

        guard !imageData.isEmpty else {
            let err = ReportParsingError.invalidImageData
            error = err
            throw err
        }

        var lastError: Error?

        for attempt in 0...maxRetries {
            do {
                progress = Double(attempt) / Double(maxRetries + 1) * 0.5

                let request = buildRequest(imageData: imageData, model: model)

                progress = 0.5 + Double(attempt) / Double(maxRetries + 1) * 0.3

                let response = try await service.sendVisionRequest(request)

                progress = 0.8

                let parsedReport = try parseResponse(response.content)

                progress = 1.0

                let reportDate = parseDate(parsedReport.safeReportDate)

                return (
                    hospitalName: parsedReport.safeHospitalName,
                    reportDate: reportDate,
                    items: parsedReport.safeItems
                )
            } catch {
                lastError = error
                if attempt < maxRetries {
                    // 短暫等待後重試
                    try? await Task.sleep(for: .seconds(1))
                }
            }
        }

        let finalError = lastError ?? ReportParsingError.parsingFailed("已達最大重試次數。")
        self.error = finalError
        throw finalError
    }

    // MARK: - Private Helpers

    private func buildRequest(imageData: Data, model: String? = nil) -> LLMRequest {
        let systemMessage = LLMChatMessage(
            role: .system,
            text: HealthReportParsingPrompt.buildPrompt()
        )

        let userMessage = LLMChatMessage(
            role: .user,
            content: [
                .text(String(localized: "請解析這份健康檢查報告。")),
                .imageData(imageData, mimeType: "image/jpeg")
            ]
        )

        return LLMRequest(
            messages: [systemMessage, userMessage],
            model: model,
            temperature: 0.1,
            responseFormat: .json
        )
    }

    private func parseResponse(_ content: String) throws -> ParsedReport {
        // 嘗試清除可能的 markdown 包裹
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
            throw ReportParsingError.invalidJSON("無法將回應轉換為 UTF-8 資料。")
        }

        do {
            let decoder = JSONDecoder()
            return try decoder.decode(ParsedReport.self, from: data)
        } catch {
            throw ReportParsingError.invalidJSON(error.localizedDescription)
        }
    }

    private func parseDate(_ dateString: String) -> Date? {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter.date(from: dateString)
    }
}
