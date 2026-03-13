import SwiftUI
import SwiftData
import Observation

@Observable
final class YearlyComparisonViewModel {

    // MARK: - Properties

    var selectedYears: [Int] = []
    var comparisonResult: String?
    var isAnalyzing: Bool = false

    // MARK: - Available Years

    func loadAvailableYears(from reports: [HealthReport]) -> [Int] {
        let years = Set(reports.map { $0.year })
        return years.sorted(by: >)
    }

    // MARK: - Comparison

    func generateComparison(
        reports: [HealthReport],
        using service: LLMServiceProtocol,
        model: String? = nil
    ) async {
        guard selectedYears.count >= 2 else { return }

        isAnalyzing = true
        comparisonResult = nil

        // Build report data for selected years
        let filteredReports = reports.filter { selectedYears.contains($0.year) }
        let promptData: [(year: Int, items: [(name: String, value: String, status: String)])] =
            filteredReports.map { report in
                let items = report.items.map { item in
                    (name: item.itemName, value: item.valueString, status: item.status.rawValue)
                }
                return (year: report.year, items: items)
            }

        let prompt = YearlyComparisonPrompt.buildPrompt(reports: promptData)

        let systemMessage = LLMChatMessage(
            role: .system,
            text: prompt
        )
        let userMessage = LLMChatMessage(
            role: .user,
            text: String(localized: "請根據上述資料進行年度比較分析。")
        )
        let request = LLMRequest(
            messages: [systemMessage, userMessage],
            model: model,
            temperature: 0.3,
            responseFormat: .json
        )

        do {
            let response = try await service.sendRequest(request)
            comparisonResult = response.content
        } catch {
            comparisonResult = String(localized: "分析失敗：\(error.localizedDescription)")
        }

        isAnalyzing = false
    }

    // MARK: - Chart Data

    func getChartData(
        for itemName: String,
        from reports: [HealthReport]
    ) -> [(year: Int, value: Double)] {
        var result: [(year: Int, value: Double)] = []

        let sortedReports = reports.sorted { $0.year < $1.year }

        for report in sortedReports {
            if let item = report.items.first(where: { $0.itemName == itemName }),
               let value = item.value
            {
                result.append((year: report.year, value: value))
            }
        }

        return result
    }
}
