import SwiftUI
import SwiftData
import Charts

struct YearlyComparisonView: View {

    @Query(sort: \HealthReport.reportDate, order: .reverse)
    private var reports: [HealthReport]

    @Environment(LLMServiceManager.self) private var llmManager
    @Environment(\.modelContext) private var modelContext

    @State private var selectedYears: Set<Int> = []
    @State private var expandedItem: String?
    @State private var searchText = ""

    // AI 分析
    @State private var aiAnalysis: String = ""
    @State private var isAnalyzing = false
    @State private var showAISheet = false

    private var availableYears: [Int] {
        Array(Set(reports.map(\.year))).sorted()
    }

    /// 所有項目按分類分組，每個項目包含各年份數據
    private var groupedComparisonData: [(category: HealthItemCategory, items: [ComparisonItem])] {
        // 收集所選年份中所有項目
        let filteredReports = reports.filter { selectedYears.contains($0.year) }
        var itemMap: [String: ComparisonItem] = [:]

        for report in filteredReports {
            for item in report.items {
                if itemMap[item.itemName] == nil {
                    itemMap[item.itemName] = ComparisonItem(
                        name: item.itemName,
                        nameEN: item.itemNameEN,
                        category: item.category,
                        unit: item.unit,
                        referenceRange: item.referenceRange,
                        sortOrder: item.sortOrder,
                        yearlyData: []
                    )
                }
                itemMap[item.itemName]?.yearlyData.append(
                    YearlyValue(
                        year: report.year,
                        value: item.value,
                        valueString: item.valueString,
                        status: item.status
                    )
                )
            }
        }

        // 排序 yearlyData
        for key in itemMap.keys {
            itemMap[key]?.yearlyData.sort { $0.year < $1.year }
        }

        let allItems = Array(itemMap.values)

        // 過濾搜尋
        let filtered: [ComparisonItem]
        if searchText.isEmpty {
            filtered = allItems
        } else {
            filtered = allItems.filter {
                $0.name.localizedCaseInsensitiveContains(searchText) ||
                $0.nameEN.localizedCaseInsensitiveContains(searchText)
            }
        }

        // 按分類分組
        let dict = Dictionary(grouping: filtered, by: \.category)
        return HealthItemCategory.allCases.compactMap { category in
            guard let items = dict[category], !items.isEmpty else { return nil }
            return (category: category, items: items.sorted {
                if $0.sortOrder != $1.sortOrder { return $0.sortOrder < $1.sortOrder }
                return $0.name < $1.name
            })
        }
    }

    var body: some View {
        List {
            yearSelectionSection

            if reports.isEmpty {
                ContentUnavailableView("尚無報告", systemImage: "doc.text.magnifyingglass", description: Text("請先上傳健檢報告"))
            } else {
                ForEach(groupedComparisonData, id: \.category) { group in
                    Section {
                        ForEach(group.items, id: \.name) { item in
                            comparisonRow(item)
                        }
                    } header: {
                        Label(group.category.displayName, systemImage: group.category.icon)
                            .foregroundStyle(group.category.color)
                    }
                }
            }
        }
        .searchable(text: $searchText, prompt: "搜尋檢查項目")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showAISheet = true
                } label: {
                    Label("AI 分析", systemImage: "sparkles")
                }
                .disabled(groupedComparisonData.isEmpty)
            }
        }
        .sheet(isPresented: $showAISheet) {
            aiAnalysisSheet
        }
        .onAppear {
            if selectedYears.isEmpty {
                selectedYears = Set(availableYears)
            }
        }
    }

    // MARK: - Year Selection

    private var yearSelectionSection: some View {
        Section {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(availableYears, id: \.self) { year in
                        Toggle(isOn: Binding(
                            get: { selectedYears.contains(year) },
                            set: { isOn in
                                if isOn { selectedYears.insert(year) }
                                else { selectedYears.remove(year) }
                            }
                        )) {
                            Text("\(year)")
                                .font(.subheadline)
                                .fontWeight(.medium)
                        }
                        .toggleStyle(.button)
                        .buttonStyle(.bordered)
                        .tint(selectedYears.contains(year) ? .accentColor : .gray)
                    }
                }
            }
        } header: {
            Text("選擇年度")
        }
    }

    // MARK: - Comparison Row

    @ViewBuilder
    private func comparisonRow(_ item: ComparisonItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // 標題列：項目名 + 趨勢指示
            Button {
                withAnimation {
                    expandedItem = expandedItem == item.name ? nil : item.name
                }
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.name)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundStyle(.primary)
                        if !item.nameEN.isEmpty {
                            Text(item.nameEN)
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                    }

                    Spacer()

                    // 各年份數值（精簡顯示）
                    HStack(spacing: 12) {
                        ForEach(item.yearlyData, id: \.year) { data in
                            VStack(spacing: 2) {
                                Text("\(data.year)")
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                                Text(data.displayValue)
                                    .font(.caption)
                                    .fontWeight(.semibold)
                                    .foregroundStyle(data.status.color)
                            }
                        }
                    }

                    // 趨勢箭頭
                    if let trend = item.trend {
                        Image(systemName: trend.icon)
                            .font(.caption)
                            .foregroundStyle(trend.color)
                    }

                    Image(systemName: expandedItem == item.name ? "chevron.up" : "chevron.down")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            .buttonStyle(.plain)

            // 展開：詳細圖表
            if expandedItem == item.name {
                VStack(alignment: .leading, spacing: 8) {
                    if !item.unit.isEmpty {
                        Text("\(String(localized: "單位"))：\(item.unit)  \(String(localized: "參考"))：\(item.referenceRange)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    if item.hasNumericData {
                        comparisonChart(item)
                    } else {
                        // 非數值項目：表格顯示
                        comparisonTable(item)
                    }
                }
                .padding(.top, 4)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    // MARK: - Chart (numeric items)

    private func comparisonChart(_ item: ComparisonItem) -> some View {
        Chart {
            // 參考範圍背景
            let range = parseReferenceRange(item.referenceRange)
            if let low = range.low, let high = range.high {
                RectangleMark(
                    yStart: .value("下限", low),
                    yEnd: .value("上限", high)
                )
                .foregroundStyle(Color.green.opacity(0.1))
            }

            ForEach(item.yearlyData.filter { $0.value != nil }, id: \.year) { data in
                LineMark(
                    x: .value("年度", String(data.year)),
                    y: .value("數值", data.value!)
                )
                .foregroundStyle(Color.accentColor)
                .interpolationMethod(.catmullRom)

                PointMark(
                    x: .value("年度", String(data.year)),
                    y: .value("數值", data.value!)
                )
                .foregroundStyle(data.status.color)
                .symbolSize(60)
                .annotation(position: .top) {
                    Text(String(format: "%.1f", data.value!))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(height: 180)
        .chartYAxis {
            AxisMarks(position: .leading)
        }
    }

    // MARK: - Table (non-numeric items)

    private func comparisonTable(_ item: ComparisonItem) -> some View {
        VStack(spacing: 4) {
            ForEach(item.yearlyData, id: \.year) { data in
                HStack {
                    Text("\(data.year)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(width: 50, alignment: .leading)
                    Text(data.displayValue)
                        .font(.caption)
                    Spacer()
                    Image(systemName: data.status.icon)
                        .font(.caption)
                        .foregroundStyle(data.status.color)
                }
            }
        }
        .padding(8)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - AI Analysis Sheet

    private var aiAnalysisSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if isAnalyzing {
                        ProgressView("正在分析所有檢查項目的年度變化...")
                            .frame(maxWidth: .infinity)
                            .padding(.top, 40)
                    } else if !aiAnalysis.isEmpty {
                        SimpleMarkdownView(text: aiAnalysis)
                            .padding()
                    } else {
                        VStack(spacing: 12) {
                            Image(systemName: "sparkles")
                                .font(.largeTitle)
                                .foregroundStyle(Color.accentColor)
                            Text("AI 將分析你所選年度的所有檢查項目變化趨勢，並提供健康建議。")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                            Button("開始分析") {
                                performAIAnalysis()
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                    }
                }
            }
            .navigationTitle("AI 年度比較分析")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("關閉") { showAISheet = false }
                }
                if !aiAnalysis.isEmpty {
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            aiAnalysis = ""
                            performAIAnalysis()
                        } label: {
                            Label("重新分析", systemImage: "arrow.clockwise")
                        }
                    }
                }
            }
        }
    }

    // MARK: - AI Analysis

    private func performAIAnalysis() {
        guard let service = llmManager.currentService else {
            aiAnalysis = String(localized: "請先至設定頁面配置 LLM API 金鑰。")
            return
        }

        isAnalyzing = true

        Task {
            do {
                // 組裝所有比較數據
                var dataText = ""
                for group in groupedComparisonData {
                    dataText += "## \(group.category.displayName)\n"
                    for item in group.items {
                        let values = item.yearlyData.map { "\($0.year): \($0.displayValue) (\($0.status.rawValue))" }.joined(separator: ", ")
                        dataText += "- \(item.name)（\(item.unit)，\(String(localized: "參考"))：\(item.referenceRange)）：\(values)\n"
                    }
                    dataText += "\n"
                }

                let lang = PromptManager.responseLanguage
                let systemMessage = LLMChatMessage(
                    role: .system,
                    text: """
                    You are a professional health management consultant. Based on the user's multi-year health check-up comparison data, perform an analysis in **\(lang)**:
                    1. Summarize overall trends for each indicator (improving, worsening, stable)
                    2. Highlight abnormal items and notable changes
                    3. Provide specific health advice and improvement directions
                    4. Use Markdown format with headings and lists for readability
                    """
                )
                let userMessage = LLMChatMessage(role: .user, text: dataText)

                let request = LLMRequest(
                    messages: [systemMessage, userMessage],
                    model: llmManager.currentModel,
                    temperature: 0.5
                )

                let response = try await service.sendRequest(request)
                aiAnalysis = response.content

                // 儲存分析紀錄
                let record = AIAnalysisRecord(
                    analysisType: .yearlyComparison,
                    provider: llmManager.currentProvider.displayName,
                    prompt: dataText,
                    response: response.content
                )
                modelContext.insert(record)
                try? modelContext.save()
            } catch {
                aiAnalysis = String(localized: "分析失敗：\(error.localizedDescription)")
            }

            isAnalyzing = false
        }
    }

    // MARK: - Helpers

    private func parseReferenceRange(_ range: String) -> (low: Double?, high: Double?) {
        let parts = range.replacingOccurrences(of: " ", with: "")
            .components(separatedBy: CharacterSet(charactersIn: "-~"))
        guard parts.count == 2 else { return (nil, nil) }
        return (Double(parts[0]), Double(parts[1]))
    }
}

// MARK: - Data Types

private struct ComparisonItem {
    let name: String
    let nameEN: String
    let category: HealthItemCategory
    let unit: String
    let referenceRange: String
    let sortOrder: Int
    var yearlyData: [YearlyValue]

    var hasNumericData: Bool {
        yearlyData.contains { $0.value != nil }
    }

    /// 趨勢：比較最早和最新的數值
    var trend: TrendDirection? {
        let numericData = yearlyData.compactMap { d -> (Int, Double)? in
            guard let v = d.value else { return nil }
            return (d.year, v)
        }
        guard numericData.count >= 2,
              let first = numericData.first,
              let last = numericData.last else { return nil }

        let diff = last.1 - first.1
        let threshold = first.1 * 0.02 // 2% 變化門檻
        if diff > threshold { return .up }
        if diff < -threshold { return .down }
        return .stable
    }
}

private struct YearlyValue {
    let year: Int
    let value: Double?
    let valueString: String
    let status: HealthItemStatus

    var displayValue: String {
        if let v = value {
            // 整數就不顯示小數
            return v.truncatingRemainder(dividingBy: 1) == 0
                ? String(format: "%.0f", v)
                : String(format: "%.1f", v)
        }
        return valueString
    }
}

private enum TrendDirection {
    case up, down, stable

    var icon: String {
        switch self {
        case .up: "arrow.up.right"
        case .down: "arrow.down.right"
        case .stable: "arrow.right"
        }
    }

    var color: Color {
        switch self {
        case .up: .orange
        case .down: .blue
        case .stable: .green
        }
    }
}

#Preview {
    NavigationStack {
        YearlyComparisonView()
    }
    .modelContainer(for: HealthReport.self, inMemory: true)
    .environment(LLMServiceManager())
}
