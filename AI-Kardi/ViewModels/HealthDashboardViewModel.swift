import SwiftUI
import SwiftData
import Observation

@Observable
final class HealthDashboardViewModel {

    // MARK: - Properties

    var weeklySummary: WeeklyHealthSummary?
    var aiSuggestion: String?
    var isLoading: Bool = false
    var isAnalyzing: Bool = false

    // MARK: - Dependencies

    private let healthKitService: HealthKitService

    // MARK: - Init

    init(healthKitService: HealthKitService) {
        self.healthKitService = healthKitService
    }

    // MARK: - Load Health Data

    func loadHealthData() async {
        isLoading = true

        do {
            weeklySummary = try await HealthDataAggregator.aggregateWeekly(from: healthKitService)
        } catch {
            weeklySummary = nil
        }

        isLoading = false
    }

    // MARK: - AI Suggestion

    func generateAISuggestion(
        using service: LLMServiceProtocol,
        latestReport: HealthReport?,
        model: String? = nil
    ) async {
        isAnalyzing = true
        aiSuggestion = nil

        // Build health data string
        var healthDataString = ""

        if let summary = weeklySummary {
            healthDataString += "## Apple Health 本週數據"
            for metric in HealthMetricSettings.enabledMetrics {
                if let avg = summary.metricAverages[metric], avg > 0 {
                    if metric == .bloodPressure, let bp = summary.latestBloodPressure {
                        healthDataString += "\n- 最新\(metric.displayName)：\(Int(bp.systolic))/\(Int(bp.diastolic)) \(metric.unit)"
                    } else {
                        healthDataString += "\n- 平均\(metric.displayName)：\(metric.formatValue(avg)) \(metric.unit)"
                    }
                }
            }
        }

        if let report = latestReport {
            healthDataString += "\n\n## 最新健康檢查報告（\(report.year) 年，\(report.hospitalName)）\n"
            for item in report.items {
                let statusText: String
                switch item.status {
                case .normal: statusText = "正常"
                case .abnormalHigh: statusText = "偏高"
                case .abnormalLow: statusText = "偏低"
                case .critical: statusText = "危急"
                }
                healthDataString += "- \(item.itemName)：\(item.valueString) \(item.unit)（\(statusText)）\n"
            }
        }

        guard !healthDataString.isEmpty else {
            aiSuggestion = "尚無足夠的健康數據可供分析。"
            isAnalyzing = false
            return
        }

        let prompt = HealthSuggestionPrompt.buildPrompt(healthData: healthDataString)

        let systemMessage = LLMChatMessage(role: .system, text: prompt)
        let userMessage = LLMChatMessage(role: .user, text: "請根據我的健康數據提供個人化建議。")
        let request = LLMRequest(
            messages: [systemMessage, userMessage],
            model: model,
            temperature: 0.5
        )

        do {
            let response = try await service.sendRequest(request)
            aiSuggestion = response.content
        } catch {
            aiSuggestion = "分析失敗：\(error.localizedDescription)"
        }

        isAnalyzing = false
    }
}
