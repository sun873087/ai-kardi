import Foundation
import HealthKit
import Observation

// MARK: - LLM Cycle Prediction

struct LLMCyclePrediction: Codable {
    let predictedCycleLength: Double
    let predictedPeriodDays: Double
    let predictedLutealPhase: Int
    let confidence: Double?
    let reasoning: String?
    let updatedAt: Date

    /// 是否已過期（超過 30 天）
    var isExpired: Bool {
        Date().timeIntervalSince(updatedAt) > 30 * 24 * 3600
    }

    private static let userDefaultsKey = "llm_cycle_prediction"

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.userDefaultsKey)
        }
    }

    static func loadFromCache() -> LLMCyclePrediction? {
        guard let data = UserDefaults.standard.data(forKey: userDefaultsKey),
              let prediction = try? JSONDecoder().decode(LLMCyclePrediction.self, from: data)
        else { return nil }
        return prediction.isExpired ? nil : prediction
    }

    static func clearCache() {
        UserDefaults.standard.removeObject(forKey: userDefaultsKey)
    }
}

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

    // MARK: - LLM Prediction

    var llmPrediction: LLMCyclePrediction?
    var predictionSource: String = "演算法"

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

    // MARK: - LLM Prediction Cache

    /// 從 UserDefaults 讀取快取的 LLM 預測（未過期時使用）
    func loadCachedLLMPrediction() {
        if let cached = LLMCyclePrediction.loadFromCache() {
            llmPrediction = cached
            predictionSource = String(localized: "AI 預測")
        } else {
            llmPrediction = nil
            predictionSource = String(localized: "演算法")
        }
    }

    /// 背景呼叫 LLM 取得週期預測參數
    func requestLLMPrediction(
        periods: [PeriodRecord],
        symptoms: [DailySymptomLog],
        llmManager: LLMServiceManager
    ) async {
        guard let service = llmManager.currentService else { return }

        let sorted = periods.sorted { $0.startDate < $1.startDate }
        guard !sorted.isEmpty else { return }

        // 建構歷史條目
        let cycleHistory: [CycleAwarePrompt.CycleHistoryEntry] = sorted.enumerated().map { index, record in
            let cycleLen: Int? = if index + 1 < sorted.count {
                Calendar.current.dateComponents([.day], from: record.startDate, to: sorted[index + 1].startDate).day
            } else {
                nil
            }
            let periodDays: Int? = record.endDate.map {
                max(Calendar.current.dateComponents([.day], from: record.startDate, to: $0).day ?? 1, 1)
            }
            return CycleAwarePrompt.CycleHistoryEntry(
                startDate: record.startDate,
                endDate: record.endDate,
                periodDays: periodDays,
                cycleLength: cycleLen
            )
        }

        // 近期症狀（最近 30 天）
        let thirtyDaysAgo = Calendar.current.date(byAdding: .day, value: -30, to: Date())!
        let recentSymptoms: [(date: Date, symptoms: [CycleSymptom], bbt: Double?, mucus: CervicalMucusType?)] = symptoms
            .filter { $0.date >= thirtyDaysAgo }
            .map { ($0.date, $0.symptoms, $0.basalBodyTemperature, $0.cervicalMucus) }

        let promptText = CycleAwarePrompt.buildPredictionPrompt(
            age: userAge,
            cycleHistory: cycleHistory,
            recentSymptoms: recentSymptoms
        )

        let request = LLMRequest(
            messages: [LLMChatMessage(role: .user, text: promptText)],
            model: llmManager.currentModel,
            temperature: 0.3,
            maxTokens: 500,
            responseFormat: .json
        )

        do {
            let response = try await service.sendRequest(request)
            guard let data = response.content.data(using: .utf8) else { return }

            // 解析 JSON
            struct RawPrediction: Decodable {
                let predictedCycleLength: Double
                let predictedPeriodDays: Double
                let predictedLutealPhase: Int
                let confidence: Double?
                let reasoning: String?
            }

            let raw = try JSONDecoder().decode(RawPrediction.self, from: data)

            // 驗證合理性
            guard raw.predictedCycleLength >= 15 && raw.predictedCycleLength <= 60,
                  raw.predictedPeriodDays >= 1 && raw.predictedPeriodDays <= 15,
                  raw.predictedLutealPhase >= 8 && raw.predictedLutealPhase <= 20
            else { return }

            let prediction = LLMCyclePrediction(
                predictedCycleLength: raw.predictedCycleLength,
                predictedPeriodDays: raw.predictedPeriodDays,
                predictedLutealPhase: raw.predictedLutealPhase,
                confidence: raw.confidence,
                reasoning: raw.reasoning,
                updatedAt: Date()
            )

            prediction.save()
            llmPrediction = prediction
            predictionSource = String(localized: "AI 預測")

            print("✅ [LLM 週期預測成功]")
            print("   週期: \(raw.predictedCycleLength)天, 經期: \(raw.predictedPeriodDays)天, 黃體期: \(raw.predictedLutealPhase)天")
            print("   信心度: \(raw.confidence.map { String(format: "%.0f%%", $0 * 100) } ?? "--")")
            print("   理由: \(raw.reasoning ?? "--")")

            // 用 LLM 參數重新展開月曆
            recalculatePredictions(from: periods)
        } catch {
            print("❌ [LLM 週期預測失敗] \(error)")
        }
    }

    // MARK: - Recalculate

    func recalculatePredictions(from periods: [PeriodRecord]) {
        // 嘗試取得年齡
        if userAge == nil { fetchAge() }

        let sorted = periods.sorted { $0.startDate < $1.startDate }
        let defaultCycle = CyclePredictionEngine.defaultCycleLength(age: userAge)
        let defaultPeriod = CyclePredictionEngine.defaultPeriodLength(age: userAge)

        // 演算法計算基礎值
        let algorithmCycleLength = engine.averageCycleLength(from: sorted) ?? (sorted.isEmpty ? nil : defaultCycle)
        let algorithmPeriodLength = engine.averagePeriodLength(from: sorted) ?? (sorted.isEmpty ? nil : defaultPeriod)

        // 若 LLM 預測存在且未過期 → 覆蓋演算法值
        if let llm = llmPrediction, !llm.isExpired {
            averageCycleLength = llm.predictedCycleLength
            averagePeriodLength = llm.predictedPeriodDays
            predictionSource = String(localized: "AI 預測")
            print("📊 [週期計算] 使用 AI 預測 → 週期:\(llm.predictedCycleLength)天 經期:\(llm.predictedPeriodDays)天 黃體期:\(llm.predictedLutealPhase)天")
        } else {
            averageCycleLength = algorithmCycleLength
            averagePeriodLength = algorithmPeriodLength
            if llmPrediction != nil {
                llmPrediction = nil
                predictionSource = String(localized: "演算法")
            }
            print("📊 [週期計算] 使用演算法 → 週期:\(algorithmCycleLength.map { "\($0)天" } ?? "--") 經期:\(algorithmPeriodLength.map { "\($0)天" } ?? "--")")
        }

        // 用 LLM 或演算法的 averageCycleLength 計算 nextPeriod
        if let lastPeriod = sorted.last, let avgCycle = averageCycleLength {
            predictedNextPeriod = Calendar.current.date(
                byAdding: .day,
                value: Int(avgCycle.rounded()),
                to: lastPeriod.startDate
            )
        } else {
            predictedNextPeriod = engine.predictNextPeriod(from: sorted, age: userAge)
        }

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

        // 排卵窗口：使用 LLM 黃體期或動態黃體期
        let avgCycle = averageCycleLength ?? defaultCycle
        let lutealDays: Int
        if let llm = llmPrediction, !llm.isExpired {
            lutealDays = llm.predictedLutealPhase
        } else {
            lutealDays = engine.lutealPhaseLength(cycleLength: avgCycle)
        }

        if !predictedPeriods.isEmpty {
            ovulationWindow = predictedNextPeriod.map { nextPeriod in
                Self.ovulationWindow(nextPeriodDate: nextPeriod, lutealDays: lutealDays)
            }
            ovulationWindows = predictedPeriods.map { interval in
                Self.ovulationWindow(nextPeriodDate: interval.start, lutealDays: lutealDays)
            }
            ovulationPeakDates = predictedPeriods.map { interval in
                Calendar.current.date(byAdding: .day, value: -lutealDays, to: interval.start)!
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

    // MARK: - Ovulation Helpers

    private static func ovulationWindow(nextPeriodDate: Date, lutealDays: Int) -> DateInterval {
        let cal = Calendar.current
        let ovulationDate = cal.date(byAdding: .day, value: -lutealDays, to: nextPeriodDate)!
        let windowStart = cal.date(byAdding: .day, value: -4, to: ovulationDate)!
        let windowEnd = cal.date(byAdding: .day, value: 1, to: ovulationDate)!
        return DateInterval(start: windowStart, end: windowEnd)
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
