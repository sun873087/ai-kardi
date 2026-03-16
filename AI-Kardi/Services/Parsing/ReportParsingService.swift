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

    private let pipeline = ReportParsingPipeline()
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

                let parsed = try await pipeline.parseImages(
                    [imageData],
                    using: service,
                    model: model
                )

                progress = 1.0

                let reportDate = parseDate(parsed.safeReportDate)

                return (
                    hospitalName: parsed.safeHospitalName,
                    reportDate: reportDate,
                    items: parsed.safeItems
                )
            } catch {
                lastError = error
                if attempt < maxRetries {
                    try? await Task.sleep(for: .seconds(1))
                }
            }
        }

        let finalError = lastError ?? ReportParsingError.parsingFailed("已達最大重試次數。")
        self.error = finalError
        throw finalError
    }

    // MARK: - Private Helpers

    private func parseDate(_ dateString: String) -> Date? {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter.date(from: dateString)
    }
}
