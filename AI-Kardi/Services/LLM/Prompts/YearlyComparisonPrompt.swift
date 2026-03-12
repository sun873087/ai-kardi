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
            dataSection += "\n### \(report.year) 年\n"
            for item in report.items {
                let statusText: String
                switch item.status {
                case "normal": statusText = "正常"
                case "abnormalHigh": statusText = "偏高"
                case "abnormalLow": statusText = "偏低"
                case "critical": statusText = "危急"
                default: statusText = item.status
                }
                dataSection += "- \(item.name)：\(item.value)（\(statusText)）\n"
            }
        }

        let template = PromptManager.shared.template(for: .yearlyComparison)
        return PromptManager.shared.render(template, with: ["dataSection": dataSection])
    }

    /// Hardcoded fallback（當 Bundle .txt 也不可用時）
    static let fallbackPrompt = """
        你是一位專業的健康數據分析師。請根據以下多年度的健康檢查數據，進行跨年度比較分析。

        ## 歷年健康檢查數據
        {{dataSection}}

        ## 分析要求

        1. **整體摘要**：用 2-3 句話總結整體健康狀況的變化趨勢。
        2. **逐項比較**：針對每個檢驗項目，比較各年度的數值變化，說明是否有顯著改善或惡化。
        3. **趨勢分析**：依照類別（如血脂、血糖、肝功能等）歸納整體趨勢。
        4. **健康建議**：根據分析結果，提供具體可行的健康改善建議。

        ## 注意事項

        - 請務必以**繁體中文**回覆。
        - 特別關注持續惡化的指標，並給予警示。
        - 對於改善的指標，給予正面鼓勵。
        - 請確保回傳的是**合法的 JSON 格式**，不要包含任何額外文字或 markdown 標記。

        ## 回傳格式

        請嚴格按照以下 JSON 結構回傳：

        {
          "summary": "整體健康狀況摘要",
          "comparisons": [
            {
              "itemName": "項目名稱",
              "values": [
                { "year": 2024, "value": "5.2", "status": "normal" },
                { "year": 2025, "value": "5.8", "status": "abnormalHigh" }
              ],
              "changeDescription": "該項目從正常升至偏高，需注意...",
              "riskLevel": "low|medium|high"
            }
          ],
          "trends": [
            {
              "category": "類別名稱（如血脂）",
              "trend": "improving|stable|worsening",
              "description": "趨勢描述"
            }
          ],
          "suggestions": [
            "建議一：...",
            "建議二：..."
          ]
        }
        """
}
