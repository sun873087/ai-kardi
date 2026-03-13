import Foundation

// MARK: - Codable Structs

struct YearlyComparisonResult: Codable {
    let summary: String
    let comparisons: [ItemComparison]
    let trends: [HealthTrend]
    let suggestions: [String]
}

struct ItemComparison: Codable {
    let itemName: String
    let values: [YearValue]
    let changeDescription: String
    let riskLevel: String
}

struct YearValue: Codable {
    let year: Int
    let value: String
    let status: String
}

struct HealthTrend: Codable {
    let category: String
    let trend: String
    let description: String
}

// MARK: - Prompt Template

enum YearlyComparisonPrompt {

    static func buildPrompt(
        reports: [(year: Int, items: [(name: String, value: String, status: String)])]
    ) -> String {
        var dataSection = ""
        for report in reports {
            dataSection += "\n### Year \(report.year)\n"
            for item in report.items {
                let statusText: String
                switch item.status {
                case "normal": statusText = "Normal"
                case "abnormalHigh": statusText = "High"
                case "abnormalLow": statusText = "Low"
                case "critical": statusText = "Critical"
                default: statusText = item.status
                }
                dataSection += "- \(item.name): \(item.value) (\(statusText))\n"
            }
        }

        let template = PromptManager.shared.template(for: .yearlyComparison)
        return PromptManager.shared.render(template, with: ["dataSection": dataSection])
    }

    /// Hardcoded fallback
    static let fallbackPrompt = """
        You are a professional health data analyst. Based on the following multi-year health check-up data, perform a cross-year comparative analysis.

        ## Historical Health Check-up Data
        {{dataSection}}

        ## Analysis Requirements

        1. **Overall Summary**: Summarize the overall health trend in 2-3 sentences.
        2. **Item-by-Item Comparison**: For each test item, compare values across years and explain whether there has been significant improvement or deterioration.
        3. **Trend Analysis**: Categorize trends by category (e.g., blood lipids, blood sugar, liver function).
        4. **Health Recommendations**: Based on the analysis, provide specific and actionable health improvement suggestions.

        ## Important Notes

        - All text fields in the JSON MUST be in **Traditional Chinese (zh-TW)**.
        - Pay special attention to continuously worsening indicators and provide warnings.
        - For improving indicators, give positive encouragement.
        - Ensure the response is **valid JSON format** with no additional text or markdown markers.

        ## Response Format

        Strictly follow this JSON structure:

        {
          "summary": "Overall health summary in Traditional Chinese",
          "comparisons": [
            {
              "itemName": "Item name in Traditional Chinese",
              "values": [
                { "year": 2024, "value": "5.2", "status": "normal" },
                { "year": 2025, "value": "5.8", "status": "abnormalHigh" }
              ],
              "changeDescription": "Change description in Traditional Chinese",
              "riskLevel": "low|medium|high"
            }
          ],
          "trends": [
            {
              "category": "Category name in Traditional Chinese",
              "trend": "improving|stable|worsening",
              "description": "Trend description in Traditional Chinese"
            }
          ],
          "suggestions": [
            "Suggestion in Traditional Chinese",
            "Suggestion in Traditional Chinese"
          ]
        }
        """
}
