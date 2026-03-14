import SwiftUI
import SwiftData

struct TodayCalorieSummaryView: View {

    @Environment(\.modelContext) private var modelContext
    @Environment(LLMServiceManager.self) private var llmManager
    @Environment(HealthKitService.self) private var healthKitService
    @Environment(MenstrualCycleService.self) private var cycleService

    @Query(sort: \HealthReport.reportDate, order: .reverse) private var reports: [HealthReport]

    @State private var todayRecords: [FoodRecord] = []
    @State private var isExpanded = false
    @State private var showMealSuggestion = false
    @State private var mealSuggestionText: String = ""
    @State private var isLoadingSuggestion = false
    @State private var showNearbyRestaurants = false

    private var target: Int { DailyCalorieTargetSetting.target }

    private var todayCalories: Double {
        todayRecords.compactMap(\.estimatedCalories).reduce(0, +)
    }

    private var remaining: Double {
        Double(target) - todayCalories
    }

    private var progress: Double {
        guard target > 0 else { return 0 }
        return min(todayCalories / Double(target), 1.5)
    }

    private var isOverBudget: Bool {
        todayCalories > Double(target)
    }

    private var todayNutrition: (protein: Double, carbs: Double, fat: Double) {
        var protein = 0.0, carbs = 0.0, fat = 0.0
        for record in todayRecords {
            if let result = record.decodedResult, let ns = result.nutritionSummary {
                protein += ns.totalProtein
                carbs += ns.totalCarbohydrates
                fat += ns.totalFat
            }
        }
        return (protein, carbs, fat)
    }

    var body: some View {
        VStack(spacing: 12) {
            // Header with ring
            Button {
                withAnimation(.easeInOut(duration: 0.3)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 16) {
                    // Ring progress
                    ZStack {
                        Circle()
                            .stroke(Color(.systemGray5), lineWidth: 8)
                            .frame(width: 64, height: 64)

                        Circle()
                            .trim(from: 0, to: min(progress, 1.0))
                            .stroke(
                                isOverBudget ? Color.red : Color.orange,
                                style: StrokeStyle(lineWidth: 8, lineCap: .round)
                            )
                            .frame(width: 64, height: 64)
                            .rotationEffect(.degrees(-90))

                        VStack(spacing: 0) {
                            Text("\(Int(todayCalories))")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                            Text("大卡")
                                .font(.system(size: 8))
                                .foregroundStyle(.secondary)
                        }
                    }

                    // Summary text
                    VStack(alignment: .leading, spacing: 4) {
                        Text("今日熱量")
                            .font(.subheadline)
                            .fontWeight(.semibold)

                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("目標")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Text("\(target)")
                                    .font(.caption)
                                    .fontWeight(.medium)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text("已攝取")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Text("\(Int(todayCalories))")
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .foregroundStyle(isOverBudget ? .red : .primary)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(isOverBudget ? "超出" : "剩餘")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Text("\(Int(abs(remaining)))")
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .foregroundStyle(isOverBudget ? .red : .green)
                            }
                        }

                        Text("今日 \(todayRecords.count) 餐")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }

                    Spacer()

                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)

            // Nutrition summary
            let nutrition = todayNutrition
            if nutrition.protein > 0 || nutrition.carbs > 0 || nutrition.fat > 0 {
                HStack(spacing: 8) {
                    miniNutritionTag("蛋白質", value: nutrition.protein, color: .red)
                    miniNutritionTag("碳水", value: nutrition.carbs, color: .blue)
                    miniNutritionTag("脂肪", value: nutrition.fat, color: .yellow)
                }
            }

            // Over budget warning
            if isOverBudget {
                HStack(spacing: 4) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption)
                    Text("已超出每日熱量目標 \(Int(abs(remaining))) 大卡")
                        .font(.caption)
                }
                .foregroundStyle(.red)
                .padding(.vertical, 4)
                .padding(.horizontal, 8)
                .background(Color.red.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 6))
            }

            // Expanded: today's meal details
            if isExpanded {
                VStack(alignment: .leading, spacing: 8) {
                    Divider()

                    if todayRecords.isEmpty {
                        Text("今天還沒有紀錄，拍張食物照片開始追蹤吧！")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    } else {
                        ForEach(todayRecords) { record in
                            HStack(spacing: 8) {
                                if let imageData = record.imageData, let uiImage = UIImage(data: imageData) {
                                    Image(uiImage: uiImage)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 36, height: 36)
                                        .clipShape(RoundedRectangle(cornerRadius: 6))
                                }

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(record.analysisResult.components(separatedBy: "\n").first ?? "未知食物")
                                        .font(.caption)
                                        .lineLimit(1)
                                    Text(record.createdAt, style: .time)
                                        .font(.caption2)
                                        .foregroundStyle(.tertiary)
                                }

                                Spacer()

                                if let cal = record.estimatedCalories {
                                    Text("\(Int(cal)) 大卡")
                                        .font(.caption)
                                        .foregroundStyle(.orange)
                                }
                            }
                        }
                    }

                    // AI meal suggestion button
                    if llmManager.currentService != nil {
                        Divider()

                        Button {
                            requestMealSuggestion()
                        } label: {
                            HStack {
                                Label("AI 推薦下一餐", systemImage: "sparkles")
                                    .font(.subheadline)
                                Spacer()
                                if isLoadingSuggestion {
                                    ProgressView()
                                        .controlSize(.small)
                                }
                            }
                        }
                        .disabled(isLoadingSuggestion)
                    }
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .task {
            await loadTodayRecords()
        }
        .sheet(isPresented: $showMealSuggestion) {
            NavigationStack {
                ScrollView {
                    SimpleMarkdownView(text: displaySuggestionText)
                        .padding()
                }
                .safeAreaInset(edge: .bottom) {
                    Button {
                        showNearbyRestaurants = true
                    } label: {
                        Label("查找附近餐廳", systemImage: "mappin.and.ellipse")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.orange)
                    .padding()
                    .background(.ultraThinMaterial)
                }
                .navigationTitle("AI 餐點建議")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("完成") { showMealSuggestion = false }
                    }
                }
                .sheet(isPresented: $showNearbyRestaurants) {
                    NearbyRestaurantView(keywords: extractedKeywords)
                }
            }
        }
    }

    // MARK: - Keyword Extraction

    private var extractedKeywords: [String] {
        NearbyRestaurantService.extractSearchKeywords(from: mealSuggestionText)
    }

    private var displaySuggestionText: String {
        mealSuggestionText.replacingOccurrences(
            of: #"<!--\s*SEARCH:.*?-->"#,
            with: "",
            options: .regularExpression
        ).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Subviews

    private func miniNutritionTag(_ label: String, value: Double, color: Color) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text("\(label) \(String(format: "%.0f", value))g")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Data

    func loadTodayRecords() async {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: Date())
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!

        let descriptor = FetchDescriptor<FoodRecord>(
            predicate: #Predicate<FoodRecord> { record in
                record.createdAt >= startOfDay && record.createdAt < endOfDay
            },
            sortBy: [SortDescriptor(\.createdAt)]
        )

        do {
            todayRecords = try modelContext.fetch(descriptor)
        } catch {
            todayRecords = []
        }
    }

    // MARK: - AI Meal Suggestion

    private func requestMealSuggestion() {
        guard let service = llmManager.currentService else { return }

        isLoadingSuggestion = true

        Task {
            do {
                // Build context about today's meals
                var mealDetails: [String] = []
                for record in todayRecords {
                    if let result = record.decodedResult {
                        let foods = result.safeFoods.map { "\($0.name) (\($0.calories) \(String(localized: "大卡")))" }.joined(separator: "、")
                        mealDetails.append("- \(foods)，\(String(localized: "共")) \(result.safeTotalCalories) \(String(localized: "大卡"))")
                    } else if let cal = record.estimatedCalories {
                        mealDetails.append("- \(Int(cal)) \(String(localized: "大卡"))")
                    }
                }

                // 現在時間
                let timeFormatter = DateFormatter()
                timeFormatter.locale = Locale(identifier: "zh_TW")
                timeFormatter.dateFormat = "yyyy年M月d日 EEEE HH:mm"
                let currentTime = timeFormatter.string(from: Date())

                // Build Apple Health + health report data
                let healthData = await buildHealthData()

                let prompt = MealSuggestionPrompt.buildPrompt(
                    todayMeals: mealDetails.isEmpty ? String(localized: "尚無紀錄") : mealDetails.joined(separator: "\n"),
                    todayCalories: Int(todayCalories),
                    remainingCalories: Int(remaining),
                    calorieTarget: target,
                    currentTime: currentTime,
                    healthData: healthData
                )

                let request = LLMRequest(
                    messages: [
                        LLMChatMessage(role: .system, text: prompt),
                        LLMChatMessage(role: .user, text: String(localized: "請根據我今日的飲食狀況，推薦適合的下一餐。"))
                    ],
                    model: llmManager.currentModel,
                    temperature: 0.7
                )

                let response = try await service.sendRequest(request)
                mealSuggestionText = response.content

                // Save AI analysis record
                let aiRecord = AIAnalysisRecord(
                    analysisType: .mealSuggestion,
                    provider: llmManager.currentProvider.rawValue,
                    prompt: prompt,
                    response: response.content
                )
                modelContext.insert(aiRecord)
                try? modelContext.save()

                showMealSuggestion = true
            } catch {
                mealSuggestionText = String(localized: "建議生成失敗：\(error.localizedDescription)")
                showMealSuggestion = true
            }

            isLoadingSuggestion = false
        }
    }
    // MARK: - Build Health Data

    private func buildHealthData() async -> String? {
        var parts: [String] = []

        // Apple Health 今日數據 — 動態迭代啟用的指標
        if healthKitService.isAuthorized {
            let calendar = Calendar.current
            let now = Date()
            let todayStart = calendar.startOfDay(for: now)
            let todayRange = DateInterval(start: todayStart, end: now)

            let metricsData = await healthKitService.fetchEnabledMetrics(for: todayRange)
            var healthSection = "## \(String(localized: "今日 Apple Health 數據"))"

            for metric in HealthMetricSettings.enabledMetrics {
                guard let data = metricsData[metric], !data.isEmpty else { continue }

                if metric == .bloodPressure {
                    // 血壓特殊處理
                    if let bpData = try? await healthKitService.fetchBloodPressure(for: todayRange),
                       let latest = bpData.last {
                        healthSection += "\n- \(metric.displayName)：\(Int(latest.systolic))/\(Int(latest.diastolic)) \(metric.unit)"
                    }
                } else {
                    let value: Double
                    switch metric.aggregationOption {
                    case .cumulativeSum:
                        value = data.reduce(0) { $0 + $1.value }
                    default:
                        value = data.last?.value ?? 0
                    }
                    if value > 0 {
                        healthSection += "\n- \(metric.displayName)：\(metric.formatValue(value)) \(metric.unit)"
                    }
                }
            }
            parts.append(healthSection)
        }

        // 最新一份健檢報告
        if let report = reports.first {
            var reportSection = "## \(String(localized: "健康檢查報告"))（\(report.year)\(String(localized: "年"))，\(report.hospitalName)）"
            for item in report.items {
                let statusText: String
                switch item.status {
                case .normal: statusText = String(localized: "正常")
                case .abnormalHigh: statusText = String(localized: "偏高")
                case .abnormalLow: statusText = String(localized: "偏低")
                case .critical: statusText = String(localized: "危急")
                }
                reportSection += "\n- \(item.itemName)：\(item.valueString) \(item.unit)（\(statusText)）"
            }
            parts.append(reportSection)
        }

        // 經期追蹤資料
        if let cycleSection = CycleAwarePrompt.buildCycleDataSummary(cycleService: cycleService) {
            parts.append(cycleSection)
        }

        return parts.isEmpty ? nil : parts.joined(separator: "\n\n")
    }
}

#Preview {
    TodayCalorieSummaryView()
        .padding()
        .modelContainer(for: [FoodRecord.self, HealthReport.self], inMemory: true)
        .environment(LLMServiceManager())
        .environment(HealthKitService())
}
