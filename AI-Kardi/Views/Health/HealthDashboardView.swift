import SwiftUI
import Charts
import SwiftData

struct HealthDashboardView: View {

    // 字典驅動的健康資料
    @State private var todayData: [HealthMetric: Double] = [:]
    @State private var weeklyData: [HealthMetric: [(date: Date, value: Double)]] = [:]
    @State private var weeklyAvg: [HealthMetric: Double] = [:]

    // 血壓 diastolic 特殊處理
    @State private var todayDiastolic: Double = 0

    // 水分攝取
    @State private var todayWaterIntake: Double = 0
    @State private var isSavingWater = false

    // 體重趨勢
    @State private var weightTrendData: [(date: Date, value: Double)] = []
    @State private var weightTrendDays: Int = 30

    @State private var isLoading = false
    @State private var errorMessage: String?

    @State private var aiSuggestion: String = ""
    @State private var aiSuggestionDate: Date?
    @State private var isGeneratingSuggestion = false
    @State private var showSuggestionSheet = false

    @Environment(\.modelContext) private var modelContext
    @Environment(HealthKitService.self) private var healthKitService
    @Environment(LLMServiceManager.self) private var llmManager
    @Environment(WeatherService.self) private var weatherService
    @Environment(MenstrualCycleService.self) private var cycleService

    @Query(sort: \HealthReport.reportDate, order: .reverse) private var reports: [HealthReport]
    @Query(sort: \FoodRecord.createdAt, order: .reverse) private var allFoodRecords: [FoodRecord]
    @Query(sort: \DailySymptomLog.date, order: .reverse) private var symptomLogs: [DailySymptomLog]

    private var enabledMetrics: [HealthMetric] {
        HealthMetricSettings.enabledMetrics
    }

    /// 今日飲食紀錄
    private var todayFoodRecords: [FoodRecord] {
        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: Date())
        return allFoodRecords.filter { $0.createdAt >= todayStart }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                if !healthKitService.isAuthorized {
                    authorizationSection
                } else {
                    weatherCard
                    aiSuggestionCard
                    todaySection
                    if enabledMetrics.contains(.dietaryWater) {
                        waterIntakeSection
                    }
                    if enabledMetrics.contains(.weight) {
                        weightTrendSection
                    }
                    weeklySection
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .padding()
                }
            }
            .padding()
        }
        .navigationTitle("健康儀表板")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(destination: SettingsView()) {
                    Image(systemName: "gearshape")
                }
            }
        }
        .task {
            loadLatestSuggestion()
            async let weatherTask: () = weatherService.fetchWeather()
            if healthKitService.isAuthorized {
                await loadHealthData()
                if enabledMetrics.contains(.dietaryWater) {
                    await loadWaterIntake()
                }
            }
            await weatherTask
        }
        .onAppear {
            // 從設定回來時，enabledMetrics 可能已變更，需重新載入
            if healthKitService.isAuthorized {
                Task {
                    await loadHealthData()
                    if enabledMetrics.contains(.dietaryWater) {
                        await loadWaterIntake()
                    }
                }
            }
        }
        .sheet(isPresented: $showSuggestionSheet) {
            suggestionSheetView
        }
        .overlay {
            if isLoading {
                LoadingOverlay(message: "載入健康資料...")
            }
        }
    }

    // MARK: - Authorization

    private var authorizationSection: some View {
        VStack(spacing: 16) {
            Image(systemName: "heart.text.square")
                .font(.system(size: 60))
                .foregroundStyle(.pink)

            Text("需要 Apple Health 授權")
                .font(.title3)
                .fontWeight(.semibold)

            Text("請授權存取 Apple Health 資料以顯示健康數據。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button {
                requestAuthorization()
            } label: {
                Label("授權 Apple Health", systemImage: "heart.fill")
                    .frame(maxWidth: .infinity)
                    .padding()
            }
            .buttonStyle(.borderedProminent)
            .tint(.pink)
        }
        .padding(.vertical, 40)
    }

    // MARK: - Today Section

    private var todaySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("今日", systemImage: "sun.max.fill")
                .font(.headline)
                .foregroundStyle(.primary)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(enabledMetrics.filter { $0 != .dietaryWater }) { metric in
                    if metric == .bloodPressure {
                        let sys = todayData[.bloodPressure] ?? 0
                        let dia = todayDiastolic
                        let displayValue = sys > 0 ? "\(Int(sys))/\(Int(dia))" : "--"
                        todayCard(title: metric.displayName, value: displayValue, unit: metric.unit, icon: metric.icon, color: metric.color)
                    } else {
                        let value = todayData[metric] ?? 0
                        todayCard(title: metric.displayName, value: metric.formatValue(value), unit: metric.unit, icon: metric.icon, color: metric.color)
                    }
                }
            }
        }
    }

    private func todayCard(title: String, value: String, unit: String, icon: String, color: Color) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(color)
                .font(.title3)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(value)
                        .font(.title3)
                        .fontWeight(.bold)
                    Text(unit)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Water Intake Section

    private var waterIntakeSection: some View {
        let target = DailyWaterTargetSetting.target
        let progress = target > 0 ? min(todayWaterIntake / Double(target), 1.5) : 0
        let isComplete = todayWaterIntake >= Double(target)

        return VStack(spacing: 14) {
            HStack {
                Label("水分攝取", systemImage: "drop.fill")
                    .font(.headline)
                    .foregroundStyle(.primary)
                Spacer()
                if isComplete {
                    Label("已達標", systemImage: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(.green)
                }
            }

            HStack(spacing: 20) {
                // 圓形進度環
                ZStack {
                    Circle()
                        .stroke(Color(.systemGray4), lineWidth: 10)

                    Circle()
                        .trim(from: 0, to: min(progress, 1.0))
                        .stroke(
                            isComplete ? Color.green : Color.cyan,
                            style: StrokeStyle(lineWidth: 10, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .animation(.easeInOut(duration: 0.3), value: todayWaterIntake)

                    VStack(spacing: 0) {
                        Text(String(format: "%.0f", todayWaterIntake))
                            .font(.system(.title3, design: .rounded))
                            .fontWeight(.bold)
                        Text("mL")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(width: 80, height: 80)

                VStack(alignment: .leading, spacing: 10) {
                    Text("目標 \(target) mL")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    // 快速加水按鈕
                    HStack(spacing: 8) {
                        waterButton(amount: 100)
                        waterButton(amount: 250)
                        waterButton(amount: 500)
                    }
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func waterButton(amount: Int) -> some View {
        Button {
            addWater(milliliters: Double(amount))
        } label: {
            Text("+\(amount)mL")
                .font(.caption)
                .fontWeight(.semibold)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.cyan.opacity(0.12))
                .foregroundStyle(.cyan)
                .clipShape(Capsule())
        }
        .disabled(isSavingWater)
    }

    private func addWater(milliliters: Double) {
        isSavingWater = true
        Task {
            do {
                try await healthKitService.saveWaterIntake(milliliters: milliliters)
                todayWaterIntake += milliliters
            } catch {
                errorMessage = String(localized: "水分記錄失敗：\(error.localizedDescription)")
            }
            isSavingWater = false
        }
    }

    private func loadWaterIntake() async {
        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: Date())
        let todayRange = DateInterval(start: todayStart, end: Date())

        if let data = try? await healthKitService.fetchMetric(.dietaryWater, for: todayRange) {
            todayWaterIntake = data.reduce(0) { $0 + $1.value }
        }
    }

    // MARK: - Weight Trend Section

    private var weightTrendSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("體重趨勢", systemImage: "scalemass.fill")
                    .font(.headline)
                    .foregroundStyle(.primary)
                Spacer()
                Picker("期間", selection: $weightTrendDays) {
                    Text("30 天").tag(30)
                    Text("90 天").tag(90)
                }
                .pickerStyle(.segmented)
                .frame(width: 140)
                .onChange(of: weightTrendDays) { _, _ in
                    Task { await loadWeightTrend() }
                }
            }

            let validWeightData = weightTrendData.filter { $0.value > 0 }

            if validWeightData.isEmpty {
                Text("暫無資料")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 60)
            } else {
                // Stats cards
                let values = validWeightData.map(\.value)
                let current = values.last ?? 0
                let minVal = values.min() ?? 0
                let maxVal = values.max() ?? 0
                let trendUp = values.count >= 2 && values.last! > values.first!
                let trendDown = values.count >= 2 && values.last! < values.first!

                HStack(spacing: 12) {
                    weightStatCard(title: "目前", value: String(format: "%.1f", current), unit: "kg")
                    weightStatCard(title: "最低", value: String(format: "%.1f", minVal), unit: "kg")
                    weightStatCard(title: "最高", value: String(format: "%.1f", maxVal), unit: "kg")
                    VStack(spacing: 2) {
                        Text("趨勢")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Image(systemName: trendUp ? "arrow.up.right" : trendDown ? "arrow.down.right" : "arrow.right")
                            .font(.title3)
                            .fontWeight(.bold)
                            .foregroundStyle(trendUp ? .red : trendDown ? .green : .gray)
                    }
                    .frame(maxWidth: .infinity)
                }

                // Chart
                Chart(validWeightData, id: \.date) { point in
                    LineMark(
                        x: .value("日期", point.date),
                        y: .value("體重", point.value)
                    )
                    .foregroundStyle(Color.orange.gradient)
                    .interpolationMethod(.catmullRom)

                    PointMark(
                        x: .value("日期", point.date),
                        y: .value("體重", point.value)
                    )
                    .foregroundStyle(.orange)
                    .symbolSize(20)
                }
                .chartYScale(domain: (minVal - 1)...(maxVal + 1))
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 5)) { value in
                        AxisValueLabel {
                            if let date = value.as(Date.self) {
                                Text(date, format: .dateTime.month(.abbreviated).day())
                                    .font(.caption2)
                            }
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                        AxisGridLine()
                        AxisValueLabel {
                            if let v = value.as(Double.self) {
                                Text(String(format: "%.0f", v))
                                    .font(.caption2)
                            }
                        }
                    }
                }
                .frame(height: 200)
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .task {
            await loadWeightTrend()
        }
    }

    private func weightStatCard(title: LocalizedStringKey, value: String, unit: String) -> some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text(value)
                    .font(.subheadline)
                    .fontWeight(.bold)
                Text(unit)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func loadWeightTrend() async {
        let calendar = Calendar.current
        let now = Date()
        guard let start = calendar.date(byAdding: .day, value: -weightTrendDays, to: now) else { return }
        let range = DateInterval(start: start, end: now)

        let results = (try? await healthKitService.fetchMetric(.weight, for: range)) ?? []
        weightTrendData = results
    }

    // MARK: - Weekly Section

    private var weeklySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("本週趨勢", systemImage: "chart.line.uptrend.xyaxis")
                .font(.headline)
                .foregroundStyle(.primary)

            ForEach(enabledMetrics) { metric in
                weeklyCardForMetric(metric)
            }
        }
    }

    private func weeklyCardForMetric(_ metric: HealthMetric) -> some View {
        let data = weeklyData[metric] ?? []
        let avg = weeklyAvg[metric] ?? 0
        let avgStr = metric == .bloodPressure
            ? (avg > 0 ? String(format: "%.0f", avg) : "--")
            : metric.formatValue(avg)
        let unitStr = metric == .steps ? String(localized: "步/天") : metric.unit

        return weeklyCard(
            title: metric.displayName,
            avgValue: avgStr,
            unit: unitStr,
            icon: metric.icon,
            color: metric.color,
            data: data
        )
    }

    private func weeklyCard(
        title: String,
        avgValue: String,
        unit: String,
        icon: String,
        color: Color,
        data: [(date: Date, value: Double)]
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .foregroundStyle(color)
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                Spacer()
                trendArrow(for: data)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(avgValue)
                        .font(.headline)
                        .fontWeight(.bold)
                    Text(unit)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            if data.count >= 2 {
                Chart(data, id: \.date) { point in
                    BarMark(
                        x: .value("日期", point.date, unit: .day),
                        y: .value("數值", point.value)
                    )
                    .foregroundStyle(color.gradient)
                    .cornerRadius(3)
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day)) { value in
                        AxisValueLabel {
                            if let date = value.as(Date.self) {
                                Text(date, format: .dateTime.weekday(.abbreviated))
                                    .font(.caption2)
                            }
                        }
                    }
                }
                .chartYAxis(.hidden)
                .frame(height: 80)
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }


    private func trendArrow(for data: [(date: Date, value: Double)]) -> some View {
        Group {
            if data.count >= 2 {
                let last = data[data.count - 1].value
                let prev = data[data.count - 2].value
                if last > prev {
                    Image(systemName: "arrow.up.right")
                        .font(.caption)
                        .foregroundStyle(.green)
                } else if last < prev {
                    Image(systemName: "arrow.down.right")
                        .font(.caption)
                        .foregroundStyle(.red)
                } else {
                    Image(systemName: "arrow.right")
                        .font(.caption)
                        .foregroundStyle(.gray)
                }
            }
        }
    }

    // MARK: - Weather Card

    private var weatherCard: some View {
        Group {
            if let weather = weatherService.currentWeather {
                HStack(spacing: 14) {
                    Image(systemName: weather.symbolName)
                        .font(.system(size: 36))
                        .foregroundStyle(.blue)
                        .frame(width: 44)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(weather.locationName)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(String(format: "%.0f°", weather.temperature))
                                .font(.title2)
                                .fontWeight(.bold)
                            Text(weather.conditionText)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 4) {
                        Label(String(format: String(localized: "體感 %.0f°"), weather.apparentTemperature), systemImage: "thermometer.medium")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Label("濕度 \(weather.humidity)%", systemImage: "humidity.fill")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        if weather.uvIndex >= 3 {
                            Label(String(format: "UV %.0f", weather.uvIndex), systemImage: "sun.max.trianglebadge.exclamationmark.fill")
                                .font(.caption2)
                                .foregroundStyle(.orange)
                        }
                    }
                }
                .padding()
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 16))
            } else if weatherService.isLoading {
                HStack {
                    ProgressView()
                        .controlSize(.small)
                    Text("取得天氣資訊中...")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
        }
    }

    // MARK: - AI Suggestion Card

    private var aiSuggestionCard: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "sparkles")
                    .foregroundStyle(.purple)
                    .font(.title2)

                VStack(alignment: .leading, spacing: 2) {
                    Text("AI 健康建議")
                        .font(.headline)
                    if let date = aiSuggestionDate {
                        Text(date.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    } else {
                        Text("尚未產生建議")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }

                Spacer()

                if isGeneratingSuggestion {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }

            // 預覽摘要（最多 2 行）
            if !aiSuggestion.isEmpty {
                Text(aiSuggestion.replacingOccurrences(of: "#", with: "").trimmingCharacters(in: .whitespacesAndNewlines))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if llmManager.currentService == nil {
                Text("請先至設定頁面配置 LLM API 金鑰")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .onTapGesture {
            if !isGeneratingSuggestion {
                showSuggestionSheet = true
            }
        }
    }

    // MARK: - Suggestion Sheet

    private var suggestionSheetView: some View {
        NavigationStack {
            HealthSuggestionHistoryView(
                currentSuggestion: aiSuggestion,
                currentDate: aiSuggestionDate,
                isGenerating: isGeneratingSuggestion,
                canGenerate: llmManager.currentService != nil,
                onGenerate: { generateAISuggestion() },
                onDismiss: { showSuggestionSheet = false }
            )
        }
    }

    // MARK: - Actions

    private func requestAuthorization() {
        Task {
            do {
                try await healthKitService.requestAuthorization()
                await loadHealthData()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func loadHealthData() async {
        isLoading = true
        defer { isLoading = false }

        let calendar = Calendar.current
        let now = Date()
        let weekAgo = calendar.date(byAdding: .day, value: -7, to: now)!
        let weekRange = DateInterval(start: weekAgo, end: now)
        let todayStart = calendar.startOfDay(for: now)
        let todayRange = DateInterval(start: todayStart, end: now)

        // 取得今日與週資料
        let todayResults = await healthKitService.fetchEnabledMetrics(for: todayRange)
        let weekResults = await healthKitService.fetchEnabledMetrics(for: weekRange)

        // 今日資料：取最後一筆或加總
        var newTodayData: [HealthMetric: Double] = [:]
        for (metric, data) in todayResults {
            switch metric.aggregationOption {
            case .cumulativeSum:
                newTodayData[metric] = data.reduce(0) { $0 + $1.value }
            default:
                newTodayData[metric] = data.last?.value ?? 0
            }
        }
        todayData = newTodayData

        // 血壓 diastolic 特殊處理
        if enabledMetrics.contains(.bloodPressure) {
            if let bpData = try? await healthKitService.fetchBloodPressure(for: todayRange),
               let latest = bpData.last {
                todayDiastolic = latest.diastolic
            }
        }

        // 週資料
        weeklyData = weekResults

        // 週平均
        var newWeeklyAvg: [HealthMetric: Double] = [:]
        for (metric, data) in weekResults {
            newWeeklyAvg[metric] = average(of: data, excludeZero: metric != .steps)
        }
        weeklyAvg = newWeeklyAvg
    }

    private func average(of data: [(date: Date, value: Double)], excludeZero: Bool = false) -> Double {
        let values = excludeZero ? data.map(\.value).filter { $0 > 0 } : data.map(\.value)
        guard !values.isEmpty else { return 0 }
        return values.reduce(0, +) / Double(values.count)
    }

    private func generateAISuggestion() {
        guard let service = llmManager.currentService else {
            errorMessage = String(localized: "請先至設定頁面配置 LLM API 金鑰。")
            return
        }

        isGeneratingSuggestion = true
        errorMessage = nil

        Task {
            // 現在時間
            let now = Date()
            let timeFormatter = DateFormatter()
            timeFormatter.locale = Locale(identifier: "zh_TW")
            timeFormatter.dateFormat = "yyyy年M月d日 EEEE HH:mm"

            // 組合健康數據摘要
            var healthDataString = """
            ## \(String(localized: "現在時間"))
            \(timeFormatter.string(from: now))
            """

            // 天氣資訊
            if let weather = weatherService.currentWeather {
                healthDataString += """

                \n## \(String(localized: "當前天氣"))（\(weather.locationName)）
                - \(String(localized: "天氣"))：\(weather.conditionText)
                - \(String(localized: "氣溫"))：\(String(format: "%.0f", weather.temperature))°C（\(String(localized: "體感")) \(String(format: "%.0f", weather.apparentTemperature))°C）
                - \(String(localized: "濕度"))：\(weather.humidity)%
                - \(String(localized: "風速"))：\(String(format: "%.1f", weather.windSpeed)) km/h
                - UV \(String(localized: "指數"))：\(String(format: "%.0f", weather.uvIndex))
                """
            }

            // 動態迭代啟用的指標
            healthDataString += "\n\n## \(String(localized: "今日 Apple Health 數據"))"
            for metric in enabledMetrics {
                if metric == .bloodPressure {
                    let sys = todayData[.bloodPressure] ?? 0
                    let dia = todayDiastolic
                    if sys > 0 {
                        healthDataString += "\n- \(metric.displayName)：\(Int(sys))/\(Int(dia)) \(metric.unit)"
                    }
                } else {
                    let value = todayData[metric] ?? 0
                    if value > 0 {
                        healthDataString += "\n- \(metric.displayName)：\(metric.formatValue(value)) \(metric.unit)"
                    }
                }
            }

            // 水分攝取
            if enabledMetrics.contains(.dietaryWater) && todayWaterIntake > 0 {
                let waterTarget = DailyWaterTargetSetting.target
                healthDataString += "\n- 水分攝取：\(Int(todayWaterIntake)) / \(waterTarget) mL"
            }

            // 今日飲食紀錄
            if !todayFoodRecords.isEmpty {
                healthDataString += "\n\n## \(String(localized: "今日飲食紀錄"))"
                var totalCalories = 0.0
                for record in todayFoodRecords {
                    let time = record.createdAt.formatted(date: .omitted, time: .shortened)
                    if let result = record.decodedResult {
                        let foodNames = result.safeFoods.map(\.name).joined(separator: "、")
                        let cal = result.safeTotalCalories
                        totalCalories += Double(cal)
                        healthDataString += "\n- \(time)：\(foodNames)（\(cal) kcal）"
                        if let nutrition = result.nutritionSummary {
                            healthDataString += "｜\(String(localized: "蛋白質")) \(String(format: "%.1f", nutrition.totalProtein))g、\(String(localized: "碳水")) \(String(format: "%.1f", nutrition.totalCarbohydrates))g、\(String(localized: "脂肪")) \(String(format: "%.1f", nutrition.totalFat))g"
                        }
                    } else if let cal = record.estimatedCalories, cal > 0 {
                        totalCalories += cal
                        healthDataString += "\n- \(time)：\(Int(cal)) kcal"
                    }
                }
                healthDataString += "\n- **\(String(localized: "今日累計熱量"))：\(String(localized: "約")) \(Int(totalCalories)) kcal**"
            } else {
                healthDataString += "\n\n## \(String(localized: "今日飲食紀錄"))\n\(String(localized: "尚無飲食紀錄。"))"
            }

            // 本週平均
            healthDataString += "\n\n## \(String(localized: "本週平均"))"
            for metric in enabledMetrics {
                let avg = weeklyAvg[metric] ?? 0
                if avg > 0 {
                    if metric == .bloodPressure {
                        healthDataString += "\n- \(String(localized: "平均"))\(metric.displayName)：\(Int(avg)) \(metric.unit)"
                    } else {
                        healthDataString += "\n- \(String(localized: "平均"))\(metric.displayName)：\(metric.formatValue(avg)) \(metric.unit)"
                    }
                }
            }

            // 加入最新一份健檢報告
            if let report = reports.first {
                healthDataString += "\n\n## \(String(localized: "健康檢查報告"))（\(report.year)\(String(localized: "年"))，\(report.hospitalName)）\n"
                for item in report.items {
                    let statusText: String
                    switch item.status {
                    case .normal: statusText = String(localized: "正常")
                    case .abnormalHigh: statusText = String(localized: "偏高")
                    case .abnormalLow: statusText = String(localized: "偏低")
                    case .critical: statusText = String(localized: "危急")
                    }
                    healthDataString += "- \(item.itemName)：\(item.valueString) \(item.unit)（\(statusText)）\n"
                }
            }

            // 經期資料（當功能啟用時）
            if let cycleSection = CycleAwarePrompt.buildCycleDataSummary(cycleService: cycleService) {
                healthDataString += "\n\n\(cycleSection)"
            }

            let prompt = HealthSuggestionPrompt.buildPrompt(healthData: healthDataString)
            let systemMessage = LLMChatMessage(role: .system, text: prompt)
            let userMessage = LLMChatMessage(role: .user, text: String(localized: "請根據我的健康數據提供個人化建議。"))
            let request = LLMRequest(messages: [systemMessage, userMessage], model: llmManager.currentModel, temperature: 0.5)

            do {
                let response = try await service.sendRequest(request)
                aiSuggestion = response.content
                aiSuggestionDate = Date()

                // 存入 SwiftData
                let record = AIAnalysisRecord(
                    analysisType: .healthSuggestion,
                    provider: llmManager.currentProvider.displayName,
                    prompt: healthDataString,
                    response: response.content
                )
                modelContext.insert(record)
                try? modelContext.save()
            } catch {
                errorMessage = String(localized: "AI 建議產生失敗：\(error.localizedDescription)")
            }

            isGeneratingSuggestion = false
        }
    }

    private func loadLatestSuggestion() {
        let type = AIAnalysisType.healthSuggestion.rawValue
        var descriptor = FetchDescriptor<AIAnalysisRecord>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1

        if let records = try? modelContext.fetch(descriptor),
           let latest = records.first(where: { $0.analysisType.rawValue == type }) {
            aiSuggestion = latest.response
            aiSuggestionDate = latest.createdAt
        }
    }
}

#Preview {
    NavigationStack {
        HealthDashboardView()
    }
    .environment(HealthKitService())
    .environment(LLMServiceManager())
    .modelContainer(for: HealthReport.self, inMemory: true)
}
