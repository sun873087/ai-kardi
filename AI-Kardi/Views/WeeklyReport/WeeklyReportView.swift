import SwiftUI
import SwiftData

struct WeeklyReportView: View {

    @Environment(\.modelContext) private var modelContext
    @Environment(LLMServiceManager.self) private var llmManager
    @Environment(HealthKitService.self) private var healthKitService
    @Environment(MenstrualCycleService.self) private var cycleService

    @Query(sort: \WeeklyReport.weekStartDate, order: .reverse)
    private var weeklyReports: [WeeklyReport]

    @Query(sort: \HealthReport.reportDate, order: .reverse)
    private var healthReports: [HealthReport]

    @State private var isGenerating = false
    @State private var generateError: String?
    @State private var showScheduleSettings = false

    var body: some View {
        List {
            generateSection

            if weeklyReports.isEmpty && !isGenerating {
                ContentUnavailableView(
                    "尚無週報",
                    systemImage: "doc.text.below.ecg",
                    description: Text("點擊上方按鈕生成本週健康週報")
                )
            } else {
                ForEach(weeklyReports) { report in
                    NavigationLink {
                        WeeklyReportDetailView(report: report)
                    } label: {
                        reportRow(report)
                    }
                }
                .onDelete(perform: deleteReports)
            }
        }
        .navigationTitle("週報")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showScheduleSettings = true
                } label: {
                    Image(systemName: "calendar.badge.clock")
                }
            }
        }
        .sheet(isPresented: $showScheduleSettings) {
            WeeklyReportScheduleView()
        }
        .overlay {
            if isGenerating {
                LoadingOverlay(message: "正在生成週報...")
            }
        }
    }

    // MARK: - Generate Section

    private var generateSection: some View {
        Section {
            Button {
                generateWeeklyReport()
            } label: {
                HStack {
                    Label("生成本週週報", systemImage: "wand.and.stars")
                    Spacer()
                    if isGenerating {
                        ProgressView()
                    }
                }
            }
            .disabled(isGenerating || llmManager.currentService == nil)

            if llmManager.currentService == nil {
                Text("請先至設定頁面配置 LLM API 金鑰")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            if let generateError {
                Text(generateError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            // 顯示排程狀態
            let schedule = WeeklyReportSchedule.current
            if schedule.enabled {
                HStack {
                    Image(systemName: "clock.fill")
                        .foregroundStyle(.secondary)
                    Text("自動生成：每\(schedule.dayName) \(schedule.timeString)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: - Report Row

    private func reportRow(_ report: WeeklyReport) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(report.weekLabel)
                    .font(.headline)
                Spacer()
                Text(report.provider)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color(.systemGray5))
                    .clipShape(Capsule())
            }

            Text(report.createdAt.formatted(date: .abbreviated, time: .shortened))
                .font(.caption)
                .foregroundStyle(.secondary)

            // 內容預覽
            Text(report.content.prefix(100) + (report.content.count > 100 ? "..." : ""))
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(.vertical, 4)
    }

    // MARK: - Delete

    private func deleteReports(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(weeklyReports[index])
        }
        try? modelContext.save()
    }

    // MARK: - Generate

    private func generateWeeklyReport() {
        guard let service = llmManager.currentService else { return }

        isGenerating = true
        generateError = nil

        Task {
            do {
                let calendar = Calendar.current
                let today = Date()
                // 本週一到今天
                let weekStart = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today
                let weekEnd = today

                let weekData = await gatherWeekData(from: weekStart, to: weekEnd)

                let prompt = WeeklyReportPrompt.buildPrompt(weekData: weekData)
                let systemMessage = LLMChatMessage(role: .system, text: prompt)
                let userMessage = LLMChatMessage(role: .user, text: "請根據我本週的健康數據撰寫週報。")

                let request = LLMRequest(
                    messages: [systemMessage, userMessage],
                    model: llmManager.currentModel,
                    temperature: 0.5
                )

                let response = try await service.sendRequest(request)

                let report = WeeklyReport(
                    weekStartDate: weekStart,
                    weekEndDate: weekEnd,
                    content: response.content,
                    provider: llmManager.currentProvider.displayName
                )
                modelContext.insert(report)
                try? modelContext.save()
            } catch {
                generateError = "生成失敗：\(error.localizedDescription)"
            }

            isGenerating = false
        }
    }

    // MARK: - Gather Week Data

    private func gatherWeekData(from start: Date, to end: Date) async -> String {
        var data = ""
        let dateRange = DateInterval(start: start, end: end)
        let formatter = DateFormatter()
        formatter.dateFormat = "M/d (E)"
        formatter.locale = Locale(identifier: "zh_TW")

        // HealthKit 數據 — 動態迭代啟用的指標
        if healthKitService.isAuthorized {
            let metricsData = await healthKitService.fetchEnabledMetrics(for: dateRange)
            let enabledMetrics = HealthMetricSettings.enabledMetrics

            for metric in enabledMetrics {
                guard let metricData = metricsData[metric] else { continue }
                let validData = metric == .steps ? metricData : metricData.filter { $0.value > 0 }
                guard !validData.isEmpty else { continue }

                data += "## \(metric.displayName)\n"
                for day in validData {
                    data += "- \(formatter.string(from: day.date))：\(metric.formatValue(day.value)) \(metric.unit)\n"
                }
                let avg = validData.map(\.value).reduce(0, +) / Double(validData.count)
                data += "- 平均：\(metric.formatValue(avg)) \(metric.unit)/天\n\n"
            }

            // 血壓特殊處理：顯示收縮壓/舒張壓格式
            if HealthMetricSettings.isEnabled(.bloodPressure),
               let bpData = try? await healthKitService.fetchBloodPressure(for: dateRange),
               !bpData.isEmpty {
                data += "## 血壓（收縮壓/舒張壓）\n"
                for day in bpData {
                    data += "- \(formatter.string(from: day.date))：\(Int(day.systolic))/\(Int(day.diastolic)) mmHg\n"
                }
                data += "\n"
            }
        }

        // 飲食紀錄
        let foodDescriptor = FetchDescriptor<FoodRecord>(
            predicate: #Predicate<FoodRecord> { record in
                record.createdAt >= start && record.createdAt <= end
            },
            sortBy: [SortDescriptor(\.createdAt)]
        )
        if let foods = try? modelContext.fetch(foodDescriptor), !foods.isEmpty {
            data += "## 本週飲食紀錄（\(foods.count) 筆）\n"
            for food in foods {
                let dateStr = formatter.string(from: food.createdAt)
                let cal = food.estimatedCalories.map { "\(Int($0)) kcal" } ?? "未知熱量"
                data += "- \(dateStr)：\(cal) — \(food.analysisResult.prefix(80))\n"
            }
            data += "\n"
        }

        // 最新一份健檢報告的異常項目
        let abnormalItems = (healthReports.first?.items ?? []).filter { $0.status != .normal }
        if !abnormalItems.isEmpty {
            data += "## 健檢異常項目（供追蹤）\n"
            for item in abnormalItems {
                let statusText: String
                switch item.status {
                case .normal: statusText = "正常"
                case .abnormalHigh: statusText = "偏高"
                case .abnormalLow: statusText = "偏低"
                case .critical: statusText = "危急"
                }
                data += "- \(item.itemName)：\(item.valueString) \(item.unit)（\(statusText)，參考：\(item.referenceRange)）\n"
            }
            data += "\n"
        }

        // 經期資訊（當功能啟用時）
        if MenstrualCycleSettings.isEnabled {
            data += "## 經期追蹤\n"

            if let phase = cycleService.currentPhase {
                data += "- 目前階段：\(phase.displayName)\n"
            }
            if let day = cycleService.dayInCycle, let total = cycleService.averageCycleLength {
                data += "- 週期第 \(day) 天 / 平均 \(Int(total.rounded())) 天\n"
            }
            data += "- 模式：\(MenstrualCycleSettings.fertilityMode.displayName)\n"

            if !cycleService.anomalies.isEmpty {
                data += "- 異常：\n"
                for anomaly in cycleService.anomalies {
                    data += "  - \(anomaly.description)\n"
                }
            }

            // 本週症狀
            let symptomDescriptor = FetchDescriptor<DailySymptomLog>(
                predicate: #Predicate<DailySymptomLog> { log in
                    log.date >= start && log.date <= end
                },
                sortBy: [SortDescriptor(\.date)]
            )
            if let weekSymptoms = try? modelContext.fetch(symptomDescriptor), !weekSymptoms.isEmpty {
                data += "- 本週症狀記錄：\n"
                for log in weekSymptoms {
                    let symptoms = log.symptoms.map(\.displayName).joined(separator: "、")
                    if !symptoms.isEmpty {
                        data += "  - \(formatter.string(from: log.date))：\(symptoms)\n"
                    }
                }
            }
            data += "\n"
        }

        if data.isEmpty {
            data = "（本週無健康數據）"
        }

        return data
    }
}

#Preview {
    NavigationStack {
        WeeklyReportView()
    }
    .modelContainer(for: [WeeklyReport.self, HealthReport.self, FoodRecord.self], inMemory: true)
    .environment(LLMServiceManager())
    .environment(HealthKitService())
}
