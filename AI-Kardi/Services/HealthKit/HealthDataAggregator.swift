import Foundation
import HealthKit
import SwiftUI

// MARK: - Weekly Health Summary

struct WeeklyHealthSummary {
    let metricAverages: [HealthMetric: Double]
    let latestBloodPressure: (systolic: Double, diastolic: Double)?
    let dateRange: DateInterval
    var cyclePhase: CyclePhase?

    func formatForLLM() -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy/MM/dd"
        dateFormatter.locale = Locale(identifier: "zh_TW")

        let startStr = dateFormatter.string(from: dateRange.start)
        let endStr = dateFormatter.string(from: dateRange.end)

        var summary = """
        【\(String(localized: "每週健康摘要"))】
        \(String(localized: "期間"))：\(startStr) ~ \(endStr)
        """

        let enabled = HealthMetricSettings.enabledMetrics
        for metric in enabled {
            guard let avg = metricAverages[metric], avg > 0 else { continue }
            if metric == .bloodPressure {
                if let bp = latestBloodPressure {
                    summary += "\n- \(String(localized: "最新"))\(metric.displayName)：\(String(format: "%.0f", bp.systolic))/\(String(format: "%.0f", bp.diastolic)) \(metric.unit)"
                }
            } else {
                summary += "\n- \(String(localized: "平均"))\(metric.displayName)：\(metric.formatValue(avg)) \(metric.unit)"
            }
        }

        if let phase = cyclePhase {
            summary += "\n- \(String(localized: "經期週期階段"))：\(phase.displayName)"
        }

        return summary
    }
}

// MARK: - Health Data Aggregator

struct HealthDataAggregator {

    static func aggregateWeekly(from healthKitService: HealthKitService) async throws -> WeeklyHealthSummary {
        let calendar = Calendar.current
        let now = Date()
        guard let weekAgo = calendar.date(byAdding: .day, value: -7, to: now) else {
            throw HealthKitError.queryFailed("無法計算日期區間。")
        }

        let dateRange = DateInterval(start: weekAgo, end: now)
        let weekResults = await healthKitService.fetchEnabledMetrics(for: dateRange)

        var averages: [HealthMetric: Double] = [:]
        for (metric, data) in weekResults {
            let values: [Double]
            if metric == .steps {
                values = data.map(\.value)
            } else {
                values = data.map(\.value).filter { $0 > 0 }
            }
            guard !values.isEmpty else { continue }
            averages[metric] = values.reduce(0, +) / Double(values.count)
        }

        // 血壓特殊處理
        var latestBP: (systolic: Double, diastolic: Double)?
        if HealthMetricSettings.isEnabled(.bloodPressure) {
            if let bpData = try? await healthKitService.fetchBloodPressure(for: dateRange),
               let last = bpData.last {
                latestBP = (systolic: last.systolic, diastolic: last.diastolic)
            }
        }

        return WeeklyHealthSummary(
            metricAverages: averages,
            latestBloodPressure: latestBP,
            dateRange: dateRange
        )
    }
}
