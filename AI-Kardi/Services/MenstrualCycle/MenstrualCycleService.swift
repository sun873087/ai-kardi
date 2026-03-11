import Foundation
import HealthKit
import Observation

@Observable
final class MenstrualCycleService {

    // MARK: - Prediction Results

    var currentPhase: CyclePhase?
    var predictedNextPeriod: Date?
    var predictedPeriods: [DateInterval] = []
    var ovulationWindow: DateInterval?
    var ovulationWindows: [DateInterval] = []
    var ovulationPeakDates: [Date] = []
    var anomalies: [CycleAnomaly] = []
    var averageCycleLength: Double?
    var averagePeriodLength: Double?
    var dayInCycle: Int?
    var userAge: Int?

    // MARK: - Private

    private let engine = CyclePredictionEngine()
    private let healthStore = HKHealthStore()

    // MARK: - Age

    /// 取得使用者年齡：HealthKit 優先，手動設定備用
    func fetchAge() {
        // 先試 HealthKit
        if HKHealthStore.isHealthDataAvailable() {
            do {
                let dobComponents = try healthStore.dateOfBirthComponents()
                if let dob = Calendar.current.date(from: dobComponents) {
                    userAge = Calendar.current.dateComponents([.year], from: dob, to: Date()).year
                    return
                }
            } catch {
                // HealthKit 讀不到，用手動設定
            }
        }
        // 備用：手動設定的出生年份
        userAge = MenstrualCycleSettings.userAge
    }

    // MARK: - Recalculate

    func recalculatePredictions(from periods: [PeriodRecord]) {
        // 嘗試取得年齡
        if userAge == nil { fetchAge() }

        let sorted = periods.sorted { $0.startDate < $1.startDate }
        let defaultCycle = CyclePredictionEngine.defaultCycleLength(age: userAge)
        let defaultPeriod = CyclePredictionEngine.defaultPeriodLength(age: userAge)

        averageCycleLength = engine.averageCycleLength(from: sorted) ?? (sorted.isEmpty ? nil : defaultCycle)
        averagePeriodLength = engine.averagePeriodLength(from: sorted) ?? (sorted.isEmpty ? nil : defaultPeriod)
        predictedNextPeriod = engine.predictNextPeriod(from: sorted, age: userAge)

        // 計算未來一年的預測經期
        if let firstPredicted = predictedNextPeriod,
           let avgCycle = averageCycleLength,
           let avgPeriod = averagePeriodLength {
            var predictions: [DateInterval] = []
            let cal = Calendar.current
            let periodDays = Int(avgPeriod.rounded()) - 1
            let oneYearLater = cal.date(byAdding: .year, value: 1, to: Date())!

            var nextStart = firstPredicted
            while nextStart <= oneYearLater {
                let end = cal.date(byAdding: .day, value: periodDays, to: nextStart)!
                predictions.append(DateInterval(start: nextStart, end: end))
                nextStart = cal.date(byAdding: .day, value: Int(avgCycle.rounded()), to: nextStart)!
            }
            predictedPeriods = predictions
        } else {
            predictedPeriods = []
        }

        // 排卵窗口：有預測經期就計算（使用動態黃體期）
        let avgCycle = averageCycleLength ?? defaultCycle
        if !predictedPeriods.isEmpty {
            ovulationWindow = predictedNextPeriod.map {
                engine.predictOvulationWindow(nextPeriodDate: $0, cycleLength: avgCycle)
            }
            ovulationWindows = predictedPeriods.map { interval in
                engine.predictOvulationWindow(nextPeriodDate: interval.start, cycleLength: avgCycle)
            }
            ovulationPeakDates = predictedPeriods.map { interval in
                engine.ovulationPeakDate(nextPeriodDate: interval.start, cycleLength: avgCycle)
            }
        } else {
            ovulationWindow = nil
            ovulationWindows = []
            ovulationPeakDates = []
        }

        if let lastPeriod = sorted.last {
            let avgPeriodDays = Int((averagePeriodLength ?? defaultPeriod).rounded())
            currentPhase = engine.currentPhase(
                for: Date(),
                lastPeriodStart: lastPeriod.startDate,
                avgCycleLength: Int(avgCycle.rounded()),
                avgPeriodLength: avgPeriodDays
            )
            let days = Calendar.current.dateComponents([.day], from: lastPeriod.startDate, to: Date()).day ?? 0
            dayInCycle = days + 1
        } else {
            currentPhase = nil
            dayInCycle = nil
        }

        anomalies = engine.detectAnomalies(periods: sorted, predictedNextPeriod: predictedNextPeriod)
    }

    // MARK: - HealthKit Integration

    /// 經期相關 HealthKit 讀取類型
    static var menstrualReadTypes: Set<HKObjectType> {
        var types = Set<HKObjectType>()
        if let menstrualFlow = HKCategoryType.categoryType(forIdentifier: .menstrualFlow) {
            types.insert(menstrualFlow)
        }
        if let bbt = HKQuantityType.quantityType(forIdentifier: .basalBodyTemperature) {
            types.insert(bbt)
        }
        if let cervical = HKCategoryType.categoryType(forIdentifier: .cervicalMucusQuality) {
            types.insert(cervical)
        }
        if let ovulation = HKCategoryType.categoryType(forIdentifier: .ovulationTestResult) {
            types.insert(ovulation)
        }
        return types
    }

    /// 經期相關 HealthKit 寫入類型
    static var menstrualShareTypes: Set<HKSampleType> {
        var types = Set<HKSampleType>()
        if let menstrualFlow = HKCategoryType.categoryType(forIdentifier: .menstrualFlow) {
            types.insert(menstrualFlow)
        }
        return types
    }

    /// 寫入經期樣本到 HealthKit
    func writeMenstrualFlow(date: Date, flowIntensity: FlowIntensity) async {
        // HealthKit 寫入條件嚴格檢查，避免 NSException 崩潰
        guard HKHealthStore.isHealthDataAvailable(),
              MenstrualCycleSettings.writeToHealthKit else { return }

        guard let menstrualType = HKCategoryType.categoryType(forIdentifier: .menstrualFlow) else { return }

        // 必須已有寫入授權
        guard healthStore.authorizationStatus(for: menstrualType) == .sharingAuthorized else { return }

        // 不寫入未來日期
        let startOfDay = Calendar.current.startOfDay(for: date)
        let now = Date()
        guard startOfDay < now else { return }

        // endDate 用隔天 00:00，但不能超過現在
        let endOfDay = Calendar.current.date(byAdding: .day, value: 1, to: startOfDay)!
        let safeEndDate = min(endOfDay, now)

        // startDate 必須嚴格小於 endDate
        guard startOfDay < safeEndDate else { return }

        let hkFlowValue: Int
        switch flowIntensity {
        case .spotting: hkFlowValue = HKCategoryValueMenstrualFlow.light.rawValue
        case .light:    hkFlowValue = HKCategoryValueMenstrualFlow.light.rawValue
        case .medium:   hkFlowValue = HKCategoryValueMenstrualFlow.medium.rawValue
        case .heavy:    hkFlowValue = HKCategoryValueMenstrualFlow.heavy.rawValue
        }

        // HKCategorySample.init 在驗證失敗時拋 NSException（Swift catch 攔不住）
        // 所以只在完全確定安全的情況下才建立
        let sample = HKCategorySample(
            type: menstrualType,
            value: hkFlowValue,
            start: startOfDay,
            end: safeEndDate
        )

        do {
            try await healthStore.save(sample)
        } catch {
            print("HealthKit writeMenstrualFlow failed: \(error)")
        }
    }

    /// 從 HealthKit 取得基礎體溫資料
    func fetchBasalBodyTemperature(for dateRange: DateInterval) async throws -> [(date: Date, value: Double)] {
        guard HKHealthStore.isHealthDataAvailable(),
              let bbtType = HKQuantityType.quantityType(forIdentifier: .basalBodyTemperature) else {
            return []
        }

        let predicate = HKQuery.predicateForSamples(
            withStart: dateRange.start,
            end: dateRange.end,
            options: .strictStartDate
        )

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: bbtType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                let results = (samples as? [HKQuantitySample])?.map { sample in
                    (date: sample.startDate, value: sample.quantity.doubleValue(for: .degreeCelsius()))
                } ?? []

                continuation.resume(returning: results)
            }

            self.healthStore.execute(query)
        }
    }

    /// 從 HealthKit 取得經期資料
    func fetchMenstrualFlowFromHealthKit(for dateRange: DateInterval) async throws -> [(date: Date, flowValue: Int)] {
        guard HKHealthStore.isHealthDataAvailable(),
              let menstrualType = HKCategoryType.categoryType(forIdentifier: .menstrualFlow) else {
            return []
        }

        let predicate = HKQuery.predicateForSamples(
            withStart: dateRange.start,
            end: dateRange.end,
            options: .strictStartDate
        )

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: menstrualType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                let results = (samples as? [HKCategorySample])?.map { sample in
                    (date: sample.startDate, flowValue: sample.value)
                } ?? []

                continuation.resume(returning: results)
            }

            self.healthStore.execute(query)
        }
    }
}
