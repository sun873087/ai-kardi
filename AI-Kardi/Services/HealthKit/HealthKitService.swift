import Foundation
import HealthKit
import Observation

// MARK: - HealthKit Error

enum HealthKitError: LocalizedError {
    case notAvailable
    case authorizationDenied
    case noData
    case queryFailed(String)

    var errorDescription: String? {
        switch self {
        case .notAvailable:
            String(localized: "此裝置不支援 HealthKit。")
        case .authorizationDenied:
            String(localized: "未取得 HealthKit 存取權限。")
        case .noData:
            String(localized: "查無資料。")
        case .queryFailed(let detail):
            String(localized: "查詢失敗：\(detail)")
        }
    }
}

// MARK: - HealthKitService

@Observable
final class HealthKitService {

    // MARK: Properties

    var isAuthorized = false

    let healthStore = HKHealthStore()

    // MARK: - Init

    init() {
        checkAuthorizationStatus()
    }

    /// 檢查是否已有任一健康資料類型的讀取權限
    private func checkAuthorizationStatus() {
        guard HKHealthStore.isHealthDataAvailable() else {
            isAuthorized = false
            return
        }

        // 檢查步數權限作為代表（若使用者曾授權過，此狀態不會遺失）
        let stepType = HKQuantityType.quantityType(forIdentifier: .stepCount)!
        let status = healthStore.authorizationStatus(for: stepType)
        isAuthorized = status == .sharingAuthorized

        // sharingAuthorized 僅適用於寫入權限，讀取權限無法直接查詢
        // 改用嘗試查詢的方式確認
        if !isAuthorized {
            let predicate = HKQuery.predicateForSamples(
                withStart: Calendar.current.startOfDay(for: Date()),
                end: Date(),
                options: .strictStartDate
            )
            let query = HKSampleQuery(
                sampleType: stepType,
                predicate: predicate,
                limit: 1,
                sortDescriptors: nil
            ) { [weak self] _, samples, error in
                DispatchQueue.main.async {
                    // 如果沒有錯誤，代表有讀取權限（即使沒資料）
                    self?.isAuthorized = error == nil
                }
            }
            healthStore.execute(query)
        }
    }

    // MARK: - Read Types

    /// 一次列出所有指標的 HKObjectType（不只 enabled 的），授權時一次請求完
    private var readTypes: Set<HKObjectType> {
        var types = Set<HKObjectType>()

        for metric in HealthMetric.allCases {
            if let qId = metric.hkQuantityIdentifier,
               let qType = HKQuantityType.quantityType(forIdentifier: qId) {
                types.insert(qType)
            }
        }

        // 血壓需要 systolic + diastolic
        if let sys = HKQuantityType.quantityType(forIdentifier: .bloodPressureSystolic) {
            types.insert(sys)
        }
        if let dia = HKQuantityType.quantityType(forIdentifier: .bloodPressureDiastolic) {
            types.insert(dia)
        }

        // 睡眠是 categoryType
        if let sleepType = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis) {
            types.insert(sleepType)
        }

        // 經期相關類型（當功能啟用時也包含）
        if MenstrualCycleSettings.isEnabled {
            types.formUnion(MenstrualCycleService.menstrualReadTypes)
        }

        // 出生日期（用於年齡計算）
        if let dobType = HKCharacteristicType.characteristicType(forIdentifier: .dateOfBirth) {
            types.insert(dobType)
        }

        return types
    }

    // MARK: - User Age

    /// 從 HealthKit 取得使用者年齡（根據出生日期計算）
    func fetchUserAge() -> Int? {
        guard HKHealthStore.isHealthDataAvailable() else { return nil }
        do {
            let dobComponents = try healthStore.dateOfBirthComponents()
            guard let dob = Calendar.current.date(from: dobComponents) else { return nil }
            let age = Calendar.current.dateComponents([.year], from: dob, to: Date()).year
            return age
        } catch {
            return nil
        }
    }

    // MARK: - Generic Metric Fetch

    /// 通用單一指標 fetch
    func fetchMetric(_ metric: HealthMetric, for dateRange: DateInterval) async throws -> [(date: Date, value: Double)] {
        if metric.isSimpleQuantity {
            guard let qId = metric.hkQuantityIdentifier,
                  let qType = HKQuantityType.quantityType(forIdentifier: qId),
                  let unit = metric.hkUnit else {
                return []
            }
            return try await fetchAggregatedData(
                type: qType,
                dateRange: dateRange,
                options: metric.aggregationOption,
                unit: unit
            )
        }

        switch metric {
        case .sleep:
            let sleepData = try await fetchSleepAnalysis(for: dateRange)
            return sleepData.map { (date: $0.date, value: $0.hours) }
        case .bloodPressure:
            let bpData = try await fetchBloodPressure(for: dateRange)
            // 將 sample-based 血壓資料補齊每日
            let calendar = Calendar.current
            var bpByDay: [Date: Double] = [:]
            for item in bpData {
                let day = calendar.startOfDay(for: item.date)
                bpByDay[day] = item.systolic
            }
            var results: [(date: Date, value: Double)] = []
            var current = calendar.startOfDay(for: dateRange.start)
            while current < dateRange.end {
                results.append((date: current, value: bpByDay[current] ?? 0))
                current = calendar.date(byAdding: .day, value: 1, to: current)!
            }
            return results
        default:
            return []
        }
    }

    /// 並行 fetch 所有已啟用的指標，個別失敗填入每日 0 值佔位資料
    func fetchEnabledMetrics(for dateRange: DateInterval) async -> [HealthMetric: [(date: Date, value: Double)]] {
        let enabled = HealthMetricSettings.enabledMetrics

        return await withTaskGroup(of: (HealthMetric, [(date: Date, value: Double)]).self) { group in
            for metric in enabled {
                group.addTask {
                    if let data = try? await self.fetchMetric(metric, for: dateRange), !data.isEmpty {
                        return (metric, data)
                    }
                    // fetch 失敗或無資料 → 產生每日 0 值佔位資料
                    return (metric, Self.placeholderData(for: dateRange))
                }
            }

            var result: [HealthMetric: [(date: Date, value: Double)]] = [:]
            for await (metric, data) in group {
                result[metric] = data
            }
            return result
        }
    }

    /// 產生日期範圍內每天一筆 0 值的佔位資料
    private static func placeholderData(for dateRange: DateInterval) -> [(date: Date, value: Double)] {
        let calendar = Calendar.current
        var results: [(date: Date, value: Double)] = []
        var current = calendar.startOfDay(for: dateRange.start)
        while current < dateRange.end {
            results.append((date: current, value: 0))
            current = calendar.date(byAdding: .day, value: 1, to: current)!
        }
        return results
    }

    // MARK: - Authorization

    func requestAuthorization() async throws {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthKitError.notAvailable
        }

        // 寫入權限
        var shareTypes: Set<HKSampleType> = []

        // 水分攝取寫入權限
        if let waterType = HKQuantityType.quantityType(forIdentifier: .dietaryWater) {
            shareTypes.insert(waterType)
        }

        // 經期功能啟用時，增加經期相關寫入權限
        if MenstrualCycleSettings.isEnabled {
            shareTypes.formUnion(MenstrualCycleService.menstrualShareTypes)
        }

        try await healthStore.requestAuthorization(toShare: shareTypes, read: readTypes)
        isAuthorized = true
    }

    // MARK: - Save Water Intake

    func saveWaterIntake(milliliters: Double, date: Date = Date()) async throws {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthKitError.notAvailable
        }

        guard let waterType = HKQuantityType.quantityType(forIdentifier: .dietaryWater) else {
            throw HealthKitError.queryFailed("無法取得水分類型")
        }

        let quantity = HKQuantity(unit: .literUnit(with: .milli), doubleValue: milliliters)
        let sample = HKQuantitySample(type: waterType, quantity: quantity, start: date, end: date)
        try await healthStore.save(sample)
    }

    // MARK: - Fetch Steps

    func fetchSteps(for dateRange: DateInterval) async throws -> [(date: Date, value: Double)] {
        let stepType = HKQuantityType.quantityType(forIdentifier: .stepCount)!
        return try await fetchAggregatedData(
            type: stepType,
            dateRange: dateRange,
            options: .cumulativeSum,
            unit: .count()
        )
    }

    // MARK: - Fetch Heart Rate

    func fetchHeartRate(for dateRange: DateInterval) async throws -> [(date: Date, value: Double)] {
        let heartRateType = HKQuantityType.quantityType(forIdentifier: .heartRate)!
        let bpmUnit = HKUnit.count().unitDivided(by: .minute())
        return try await fetchAggregatedData(
            type: heartRateType,
            dateRange: dateRange,
            options: .discreteAverage,
            unit: bpmUnit
        )
    }

    // MARK: - Fetch Sleep Analysis

    func fetchSleepAnalysis(for dateRange: DateInterval) async throws -> [(date: Date, hours: Double)] {
        let sleepType = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis)!
        let predicate = HKQuery.predicateForSamples(
            withStart: dateRange.start,
            end: dateRange.end,
            options: .strictStartDate
        )

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: sleepType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: HealthKitError.queryFailed(error.localizedDescription))
                    return
                }

                guard let samples = samples as? [HKCategorySample] else {
                    continuation.resume(returning: [])
                    return
                }

                let calendar = Calendar.current
                var dailySleep: [Date: Double] = [:]

                for sample in samples {
                    // 只計算 asleepUnspecified 或更精細的睡眠階段
                    let value = sample.value
                    guard value == HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue
                        || value == HKCategoryValueSleepAnalysis.asleepCore.rawValue
                        || value == HKCategoryValueSleepAnalysis.asleepDeep.rawValue
                        || value == HKCategoryValueSleepAnalysis.asleepREM.rawValue
                    else { continue }

                    let startOfDay = calendar.startOfDay(for: sample.startDate)
                    let hours = sample.endDate.timeIntervalSince(sample.startDate) / 3600.0
                    dailySleep[startOfDay, default: 0] += hours
                }

                // 補齊範圍內每天的資料
                var result: [(date: Date, hours: Double)] = []
                var current = calendar.startOfDay(for: dateRange.start)
                let end = dateRange.end
                while current < end {
                    let hours = dailySleep[current] ?? 0
                    result.append((date: current, hours: hours))
                    current = calendar.date(byAdding: .day, value: 1, to: current)!
                }
                continuation.resume(returning: result)
            }

            healthStore.execute(query)
        }
    }

    // MARK: - Fetch Weight

    func fetchWeight(for dateRange: DateInterval) async throws -> [(date: Date, value: Double)] {
        let weightType = HKQuantityType.quantityType(forIdentifier: .bodyMass)!
        return try await fetchAggregatedData(
            type: weightType,
            dateRange: dateRange,
            options: .discreteAverage,
            unit: .gramUnit(with: .kilo)
        )
    }

    // MARK: - Fetch Blood Pressure

    func fetchBloodPressure(for dateRange: DateInterval) async throws -> [(date: Date, systolic: Double, diastolic: Double)] {
        let systolicType = HKQuantityType.quantityType(forIdentifier: .bloodPressureSystolic)!
        let diastolicType = HKQuantityType.quantityType(forIdentifier: .bloodPressureDiastolic)!
        let mmHg = HKUnit.millimeterOfMercury()

        let predicate = HKQuery.predicateForSamples(
            withStart: dateRange.start,
            end: dateRange.end,
            options: .strictStartDate
        )

        async let systolicData = fetchSamples(type: systolicType, predicate: predicate, unit: mmHg)
        async let diastolicData = fetchSamples(type: diastolicType, predicate: predicate, unit: mmHg)

        let systolicResults = try await systolicData
        let diastolicResults = try await diastolicData

        let calendar = Calendar.current
        var diastolicByDay: [Date: Double] = [:]
        for item in diastolicResults {
            let day = calendar.startOfDay(for: item.date)
            diastolicByDay[day] = item.value
        }

        return systolicResults.compactMap { item in
            let day = calendar.startOfDay(for: item.date)
            guard let diastolicValue = diastolicByDay[day] else { return nil }
            return (date: item.date, systolic: item.value, diastolic: diastolicValue)
        }
    }

    // MARK: - Private Helpers

    private func fetchAggregatedData(
        type: HKQuantityType,
        dateRange: DateInterval,
        options: HKStatisticsOptions,
        unit: HKUnit
    ) async throws -> [(date: Date, value: Double)] {
        let calendar = Calendar.current
        let anchorDate = calendar.startOfDay(for: dateRange.start)
        let daily = DateComponents(day: 1)

        let predicate = HKQuery.predicateForSamples(
            withStart: dateRange.start,
            end: dateRange.end,
            options: .strictStartDate
        )

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsCollectionQuery(
                quantityType: type,
                quantitySamplePredicate: predicate,
                options: options,
                anchorDate: anchorDate,
                intervalComponents: daily
            )

            query.initialResultsHandler = { _, collection, error in
                if let error {
                    continuation.resume(throwing: HealthKitError.queryFailed(error.localizedDescription))
                    return
                }

                guard let collection else {
                    continuation.resume(returning: [])
                    return
                }

                // 先收集 enumerateStatistics 的結果
                var statsByDay: [Date: Double] = [:]
                collection.enumerateStatistics(from: dateRange.start, to: dateRange.end) { statistics, _ in
                    let quantity: HKQuantity?
                    switch options {
                    case .cumulativeSum:
                        quantity = statistics.sumQuantity()
                    case .discreteAverage:
                        quantity = statistics.averageQuantity()
                    default:
                        quantity = statistics.averageQuantity()
                    }

                    let value = quantity?.doubleValue(for: unit) ?? 0
                    let day = calendar.startOfDay(for: statistics.startDate)
                    statsByDay[day] = value
                }

                // 補齊範圍內每天的資料（確保即使無資料也有完整天數）
                var results: [(date: Date, value: Double)] = []
                var current = calendar.startOfDay(for: dateRange.start)
                let end = dateRange.end
                while current < end {
                    results.append((date: current, value: statsByDay[current] ?? 0))
                    current = calendar.date(byAdding: .day, value: 1, to: current)!
                }

                continuation.resume(returning: results)
            }

            healthStore.execute(query)
        }
    }

    private func fetchSamples(
        type: HKQuantityType,
        predicate: NSPredicate,
        unit: HKUnit
    ) async throws -> [(date: Date, value: Double)] {
        try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: HealthKitError.queryFailed(error.localizedDescription))
                    return
                }

                let results = (samples as? [HKQuantitySample])?.map { sample in
                    (date: sample.startDate, value: sample.quantity.doubleValue(for: unit))
                } ?? []

                continuation.resume(returning: results)
            }

            healthStore.execute(query)
        }
    }
}
