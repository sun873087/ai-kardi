import SwiftUI
import SwiftData

struct CycleAIAnalysisSheet: View {

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(MenstrualCycleService.self) private var cycleService
    @Environment(LLMServiceManager.self) private var llmManager
    @Environment(HealthKitService.self) private var healthKitService

    @Query(sort: \PeriodRecord.startDate) private var periods: [PeriodRecord]
    @Query(sort: \DailySymptomLog.date, order: .reverse) private var symptomLogs: [DailySymptomLog]

    @State private var analysisResult = ""
    @State private var isAnalyzing = false
    @State private var errorMessage: String?
    @State private var analysisDate: Date?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if isAnalyzing {
                        VStack(spacing: 12) {
                            ProgressView()
                                .scaleEffect(1.2)
                            Text("AI 正在分析你的經期數據...")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 60)
                    } else if let error = errorMessage {
                        VStack(spacing: 12) {
                            Image(systemName: "exclamationmark.triangle")
                                .font(.title)
                                .foregroundStyle(.orange)
                            Text(error)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                            Button("重試") {
                                startAnalysis()
                            }
                            .foregroundStyle(.pink)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 60)
                    } else if analysisResult.isEmpty {
                        // 分析前的摘要
                        dataSummary
                    } else {
                        // 分析時間標記
                        if let date = analysisDate {
                            HStack {
                                Text("分析時間：\(date.formatted(.dateTime.month().day().hour().minute()))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                            }
                        }

                        // 分析結果（Markdown 渲染）
                        markdownContent(analysisResult)
                            .textSelection(.enabled)
                    }
                }
                .padding()
            }
            .navigationTitle("AI 經期分析")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("關閉") { dismiss() }
                        .foregroundStyle(.pink)
                }
                if !isAnalyzing {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(analysisResult.isEmpty ? "開始分析" : "重新分析") { startAnalysis() }
                            .foregroundStyle(.pink)
                            .fontWeight(.semibold)
                    }
                }
            }
            .onAppear { loadLastAnalysis() }
        }
    }

    // MARK: - Data Summary

    private var dataSummary: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("數據摘要", systemImage: "chart.bar.doc.horizontal")
                .font(.headline)
                .foregroundStyle(.pink)

            infoRow("經期記錄", String(localized: "\(periods.count) 筆"))
            infoRow("症狀記錄", String(localized: "\(symptomLogs.count) 筆"))
            infoRow("平均週期", cycleService.averageCycleLength.map { String(localized: "\(Int($0.rounded())) 天") } ?? "--")
            infoRow("平均經期", cycleService.averagePeriodLength.map { String(localized: "\(Int($0.rounded())) 天") } ?? "--")
            infoRow("目前階段", cycleService.currentPhase?.displayName ?? "--")
            infoRow("年齡", cycleService.userAge.map { String(localized: "\($0) 歲") } ?? String(localized: "未設定"))
            infoRow("模式", MenstrualCycleSettings.fertilityMode.displayName)

            Divider()

            Text("AI 會根據以上數據加上近期症狀、睡眠、運動等資訊進行綜合分析，並給出預測校正和個人化建議。")
                .font(.caption)
                .foregroundStyle(.secondary)

            if periods.isEmpty {
                HStack {
                    Image(systemName: "info.circle")
                        .foregroundStyle(.orange)
                    Text("建議先記錄至少 1 筆經期再進行分析。")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func infoRow(_ label: LocalizedStringKey, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.subheadline)
                .fontWeight(.medium)
        }
    }

    // MARK: - Markdown Rendering

    @ViewBuilder
    private func markdownContent(_ text: String) -> some View {
        let lines = text.components(separatedBy: "\n")
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                if line.hasPrefix("### ") {
                    Text(inlineMarkdown(String(line.dropFirst(4))))
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .padding(.top, 8)
                } else if line.hasPrefix("## ") {
                    Text(inlineMarkdown(String(line.dropFirst(3))))
                        .font(.headline)
                        .foregroundStyle(.pink)
                        .padding(.top, 12)
                } else if line.hasPrefix("# ") {
                    Text(inlineMarkdown(String(line.dropFirst(2))))
                        .font(.title3)
                        .fontWeight(.bold)
                        .padding(.top, 14)
                } else if line.hasPrefix("---") || line.hasPrefix("***") {
                    Divider().padding(.vertical, 4)
                } else if line.trimmingCharacters(in: .whitespaces).isEmpty {
                    Spacer().frame(height: 4)
                } else {
                    Text(inlineMarkdown(line))
                        .font(.subheadline)
                }
            }
        }
    }

    private func inlineMarkdown(_ text: String) -> AttributedString {
        (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(text)
    }

    // MARK: - Load Previous Analysis

    private func loadLastAnalysis() {
        let descriptor = FetchDescriptor<AIAnalysisRecord>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        guard let records = try? modelContext.fetch(descriptor),
              let last = records.first(where: { $0.analysisType == .cycleAnalysis }),
              !last.response.isEmpty
        else { return }

        analysisResult = last.response
        analysisDate = last.createdAt
    }

    // MARK: - Analysis

    private func startAnalysis() {
        guard let service = llmManager.currentService else {
            errorMessage = String(localized: "請先在設定中配置 LLM 服務")
            return
        }

        isAnalyzing = true
        errorMessage = nil
        analysisResult = ""

        Task {
            do {
                let prompt = await buildPrompt()
                let request = LLMRequest(
                    messages: [
                        LLMChatMessage(role: .system, content: [.text(prompt)]),
                        LLMChatMessage(role: .user, content: [.text(String(localized: "請根據我的經期數據進行完整分析。"))])
                    ],
                    model: llmManager.currentModel,
                    temperature: 0.5
                )

                let response = try await service.sendRequest(request)

                // 儲存分析記錄
                let record = AIAnalysisRecord(
                    analysisType: .cycleAnalysis,
                    provider: llmManager.currentProvider.displayName,
                    prompt: prompt,
                    response: response.content
                )
                modelContext.insert(record)
                try? modelContext.save()

                await MainActor.run {
                    analysisResult = response.content
                    analysisDate = Date()
                    isAnalyzing = false
                }
            } catch {
                await MainActor.run {
                    errorMessage = String(localized: "分析失敗：\(error.localizedDescription)")
                    isAnalyzing = false
                }
            }
        }
    }

    // MARK: - Build Prompt

    private func buildPrompt() async -> String {
        let engine = CyclePredictionEngine()
        let sorted = periods.sorted { $0.startDate < $1.startDate }

        // 建構經期歷史
        var history: [CycleAwarePrompt.CycleHistoryEntry] = []
        for (i, record) in sorted.enumerated() {
            let periodDays: Int?
            if let end = record.endDate {
                periodDays = (Calendar.current.dateComponents([.day], from: record.startDate, to: end).day ?? 0) + 1
            } else {
                periodDays = nil
            }

            let cycleLength: Int?
            if i + 1 < sorted.count {
                cycleLength = Calendar.current.dateComponents([.day], from: record.startDate, to: sorted[i + 1].startDate).day
            } else {
                cycleLength = nil
            }

            history.append(.init(
                startDate: record.startDate,
                endDate: record.endDate,
                periodDays: periodDays,
                cycleLength: cycleLength
            ))
        }

        // 近期症狀（最近 30 天）
        let thirtyDaysAgo = Calendar.current.date(byAdding: .day, value: -30, to: Date())!
        let recentSymptoms: [(date: Date, symptoms: [CycleSymptom], bbt: Double?, mucus: CervicalMucusType?)] = symptomLogs
            .filter { $0.date >= thirtyDaysAgo }
            .map { ($0.date, $0.symptoms, $0.basalBodyTemperature, $0.cervicalMucus) }

        // 黃體期
        let avgCycle = cycleService.averageCycleLength ?? CyclePredictionEngine.defaultCycleLength(age: cycleService.userAge)
        let lutealDays = engine.lutealPhaseLength(cycleLength: avgCycle)

        // 規律性
        let regularity = engine.cycleRegularity(from: sorted)

        // 排卵高峰日
        let peakDate = cycleService.ovulationPeakDates.first

        // 睡眠和運動（從 HealthKit 取近 7 天平均）
        let sevenDaysAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date())!
        let weekRange = DateInterval(start: sevenDaysAgo, end: Date())

        var sleepAvg: Double?
        if let sleepData = try? await healthKitService.fetchMetric(.sleep, for: weekRange) {
            let valid = sleepData.filter { $0.value > 0 }
            if !valid.isEmpty {
                sleepAvg = valid.map(\.value).reduce(0, +) / Double(valid.count)
            }
        }

        var exerciseAvg: Double?
        if let exerciseData = try? await healthKitService.fetchMetric(.exerciseTime, for: weekRange) {
            let valid = exerciseData.filter { $0.value > 0 }
            if !valid.isEmpty {
                exerciseAvg = valid.map(\.value).reduce(0, +) / Double(valid.count)
            }
        }

        return CycleAwarePrompt.buildFullAnalysisPrompt(
            age: cycleService.userAge,
            fertilityMode: MenstrualCycleSettings.fertilityMode,
            cycleHistory: history,
            avgCycleLength: cycleService.averageCycleLength,
            avgPeriodLength: cycleService.averagePeriodLength,
            lutealDays: lutealDays,
            regularity: regularity,
            currentPhase: cycleService.currentPhase,
            dayInCycle: cycleService.dayInCycle,
            nextPeriodDate: cycleService.predictedNextPeriod,
            ovulationWindow: cycleService.ovulationWindow,
            peakDate: peakDate,
            recentSymptoms: recentSymptoms,
            anomalies: cycleService.anomalies,
            sleepAvgHours: sleepAvg,
            exerciseAvgMinutes: exerciseAvg
        )
    }
}
