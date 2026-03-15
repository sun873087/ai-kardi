import Foundation
import Observation
import SwiftData

@Observable
final class MenstrualCycleViewModel {

    // MARK: - Calendar State

    var selectedMonth: Date = Date()
    var selectedDate: Date = Calendar.current.startOfDay(for: Date())
    var showPeriodLoggingSheet = false
    var showSymptomSheet = false
    var showAIAnalysis = false

    // MARK: - AI State

    var aiAnalysis: String = ""
    var isAnalyzing = false
    var analysisError: String?

    // MARK: - Period Logging

    /// 開始新的經期記錄
    func startPeriod(date: Date, flowIntensity: FlowIntensity, context: ModelContext, cycleService: MenstrualCycleService) {
        let startOfDay = Calendar.current.startOfDay(for: date)

        let record = PeriodRecord(startDate: startOfDay)
        context.insert(record)

        let dayLog = PeriodDayLog(date: startOfDay, flowIntensity: flowIntensity, periodRecord: record)
        context.insert(dayLog)

        try? context.save()

        // 寫入 HealthKit
        Task {
            await cycleService.writeMenstrualFlow(date: startOfDay, flowIntensity: flowIntensity)
        }

        recalculate(context: context, cycleService: cycleService)
    }

    /// 結束進行中的經期
    func endPeriod(record: PeriodRecord, date: Date, context: ModelContext, cycleService: MenstrualCycleService) {
        record.endDate = Calendar.current.startOfDay(for: date)
        try? context.save()
        recalculate(context: context, cycleService: cycleService)
    }

    /// 記錄某天的經期流量（已存在的經期記錄）
    func logDay(date: Date, flowIntensity: FlowIntensity, record: PeriodRecord, context: ModelContext, cycleService: MenstrualCycleService) {
        let startOfDay = Calendar.current.startOfDay(for: date)

        // 檢查是否已有該天的記錄
        let existing = record.dayLogs.first { Calendar.current.isDate($0.date, inSameDayAs: startOfDay) }
        if let existing {
            existing.flowIntensity = flowIntensity
        } else {
            let dayLog = PeriodDayLog(date: startOfDay, flowIntensity: flowIntensity, periodRecord: record)
            context.insert(dayLog)
        }

        try? context.save()

        Task {
            await cycleService.writeMenstrualFlow(date: startOfDay, flowIntensity: flowIntensity)
        }
    }

    /// 儲存每日症狀記錄
    func saveSymptomLog(
        date: Date,
        symptoms: [CycleSymptom],
        cervicalMucus: CervicalMucusType?,
        ovulationTestResult: OvulationTestResult?,
        basalBodyTemperature: Double?,
        notes: String,
        context: ModelContext
    ) {
        let startOfDay = Calendar.current.startOfDay(for: date)

        // 嘗試更新已有記錄
        let descriptor = FetchDescriptor<DailySymptomLog>()
        if let allLogs = try? context.fetch(descriptor),
           let existing = allLogs.first(where: { Calendar.current.isDate($0.date, inSameDayAs: startOfDay) }) {
            existing.symptoms = symptoms
            existing.cervicalMucus = cervicalMucus
            existing.ovulationTestResult = ovulationTestResult
            existing.basalBodyTemperature = basalBodyTemperature
            existing.notes = notes
        } else {
            let log = DailySymptomLog(
                date: startOfDay,
                symptoms: symptoms,
                cervicalMucus: cervicalMucus,
                ovulationTestResult: ovulationTestResult,
                basalBodyTemperature: basalBodyTemperature,
                notes: notes
            )
            context.insert(log)
        }

        try? context.save()
    }

    // MARK: - Calendar Navigation

    func previousMonth() {
        selectedMonth = Calendar.current.date(byAdding: .month, value: -1, to: selectedMonth) ?? selectedMonth
    }

    func nextMonth() {
        selectedMonth = Calendar.current.date(byAdding: .month, value: 1, to: selectedMonth) ?? selectedMonth
    }

    // MARK: - Helpers

    /// 重新計算預測（讀快取，不呼叫 LLM）
    func recalculate(context: ModelContext, cycleService: MenstrualCycleService) {
        let descriptor = FetchDescriptor<PeriodRecord>(sortBy: [SortDescriptor(\.startDate)])
        guard let periods = try? context.fetch(descriptor) else { return }

        if MenstrualCycleSettings.useLLMPrediction {
            cycleService.loadCachedLLMPrediction()
        } else {
            cycleService.llmPrediction = nil
            cycleService.predictionSource = String(localized: "演算法")
        }

        cycleService.recalculatePredictions(from: periods)
    }

    /// 重新計算預測 + 背景觸發 LLM（儲存經期後呼叫）
    func recalculateWithLLM(context: ModelContext, cycleService: MenstrualCycleService, llmManager: LLMServiceManager) {
        let descriptor = FetchDescriptor<PeriodRecord>(sortBy: [SortDescriptor(\.startDate)])
        guard let periods = try? context.fetch(descriptor) else { return }

        // 清除舊快取，強制先用演算法
        cycleService.llmPrediction = nil
        cycleService.predictionSource = String(localized: "演算法")
        cycleService.recalculatePredictions(from: periods)

        print("📊 [儲存經期] 演算法即時更新完成，背景呼叫 LLM...")

        // 背景觸發 LLM 預測
        if MenstrualCycleSettings.useLLMPrediction, llmManager.currentService != nil {
            let symptomDescriptor = FetchDescriptor<DailySymptomLog>(sortBy: [SortDescriptor(\.date, order: .reverse)])
            let symptoms = (try? context.fetch(symptomDescriptor)) ?? []

            Task { @MainActor in
                await cycleService.requestLLMPrediction(
                    periods: periods,
                    symptoms: symptoms,
                    llmManager: llmManager
                )
            }
        }
    }

    /// 找到進行中的經期記錄
    func ongoingPeriod(context: ModelContext) -> PeriodRecord? {
        let descriptor = FetchDescriptor<PeriodRecord>(
            predicate: #Predicate<PeriodRecord> { $0.endDate == nil },
            sortBy: [SortDescriptor(\.startDate, order: .reverse)]
        )
        return try? context.fetch(descriptor).first
    }

    /// 取得選定日期的症狀記錄
    func symptomLog(for date: Date, context: ModelContext) -> DailySymptomLog? {
        let startOfDay = Calendar.current.startOfDay(for: date)
        let descriptor = FetchDescriptor<DailySymptomLog>()
        guard let logs = try? context.fetch(descriptor) else { return nil }
        return logs.first { Calendar.current.isDate($0.date, inSameDayAs: startOfDay) }
    }
}
