import Foundation

// MARK: - Weekly Health Summary

struct WeeklyHealthSummary {
    let averageSteps: Double
    let averageHeartRate: Double
    let averageSleepHours: Double
    let latestWeight: Double?
    let latestBloodPressure: (systolic: Double, diastolic: Double)?
    let dateRange: DateInterval

    func formatForLLM() -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy/MM/dd"
        dateFormatter.locale = Locale(identifier: "zh_TW")

        let startStr = dateFormatter.string(from: dateRange.start)
        let endStr = dateFormatter.string(from: dateRange.end)

        var summary = """
        【每週健康摘要】
        期間：\(startStr) ~ \(endStr)

        - 平均每日步數：\(String(format: "%.0f", averageSteps)) 步
        - 平均心率：\(String(format: "%.0f", averageHeartRate)) bpm
        - 平均睡眠時數：\(String(format: "%.1f", averageSleepHours)) 小時
        """

        if let weight = latestWeight {
            summary += "\n- 最新體重：\(String(format: "%.1f", weight)) kg"
        }

        if let bp = latestBloodPressure {
            summary += "\n- 最新血壓：\(String(format: "%.0f", bp.systolic))/\(String(format: "%.0f", bp.diastolic)) mmHg"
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

        async let stepsData = healthKitService.fetchSteps(for: dateRange)
        async let heartRateData = healthKitService.fetchHeartRate(for: dateRange)
        async let sleepData = healthKitService.fetchSleepAnalysis(for: dateRange)
        async let weightData = healthKitService.fetchWeight(for: dateRange)
        async let bpData = healthKitService.fetchBloodPressure(for: dateRange)

        let steps = try await stepsData
        let heartRate = try await heartRateData
        let sleep = try await sleepData
        let weight = try await weightData
        let bloodPressure = try await bpData

        let averageSteps = steps.isEmpty ? 0 : steps.map(\.value).reduce(0, +) / Double(steps.count)
        let averageHeartRate = heartRate.isEmpty ? 0 : heartRate.map(\.value).reduce(0, +) / Double(heartRate.count)
        let averageSleepHours = sleep.isEmpty ? 0 : sleep.map(\.hours).reduce(0, +) / Double(sleep.count)
        let latestWeight = weight.last?.value
        let latestBP: (systolic: Double, diastolic: Double)? = bloodPressure.last.map {
            (systolic: $0.systolic, diastolic: $0.diastolic)
        }

        return WeeklyHealthSummary(
            averageSteps: averageSteps,
            averageHeartRate: averageHeartRate,
            averageSleepHours: averageSleepHours,
            latestWeight: latestWeight,
            latestBloodPressure: latestBP,
            dateRange: dateRange
        )
    }
}
