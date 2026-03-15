import SwiftUI
import SwiftData

private enum PeriodViewMode: String, CaseIterable {
    case month = "個月"
    case year = "年份"
}

struct PeriodLoggingSheet: View {

    let selectedDate: Date
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(MenstrualCycleService.self) private var cycleService
    @Environment(LLMServiceManager.self) private var llmManager

    @Query(sort: \PeriodRecord.startDate) private var periods: [PeriodRecord]

    /// 使用者選取的經期日期（可增減）
    @State private var selectedDays: Set<DateComponents> = []
    /// 儲存初始狀態，用於判斷是否有變更
    @State private var initialDays: Set<DateComponents> = []
    @State private var viewMode: PeriodViewMode = .month
    @State private var scrollProxy: ScrollViewProxy?

    private let cal = Calendar.current
    private let weekdaySymbols = Calendar.current.veryShortWeekdaySymbols

    /// 顯示前 12 個月到後 3 個月
    private var months: [Date] {
        let now = Date()
        return (-12...3).compactMap { offset in
            cal.date(byAdding: .month, value: offset, to: now)
        }
    }

    /// 年份列表（用於年份模式）
    private var years: [Int] {
        let now = Date()
        let currentYear = cal.component(.year, from: now)
        return Array((currentYear - 1)...(currentYear + 1))
    }

    var body: some View {
        VStack(spacing: 0) {
            // 頂部導航列
            topBar

            if viewMode == .month {
                // 星期標題列
                weekdayHeader

                // 月曆
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(months, id: \.self) { month in
                                monthSection(for: month)
                            }
                        }
                    }
                    .onAppear {
                        scrollProxy = proxy
                        loadExistingPeriodDays()
                        let todayID = dayID(Date())
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            proxy.scrollTo(todayID, anchor: .center)
                        }
                    }
                }
            } else {
                // 年份模式
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 24) {
                            ForEach(years, id: \.self) { year in
                                yearSection(for: year)
                            }
                        }
                        .padding(.horizontal, 8)
                    }
                    .onAppear {
                        scrollProxy = proxy
                        let currentYear = cal.component(.year, from: Date())
                        let currentMonth = cal.component(.month, from: Date())
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            proxy.scrollTo("year-\(currentYear)-\(currentMonth)", anchor: .center)
                        }
                    }
                }
            }

            Divider()

            // 底部取消/儲存按鈕
            HStack {
                Button("取消") {
                    dismiss()
                }
                .foregroundStyle(.pink)

                Spacer()

                Button("儲存") {
                    savePeriod()
                    dismiss()
                }
                .foregroundStyle(.pink)
                .fontWeight(.semibold)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
        }
        .background(Color(.systemBackground))
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.body)
                    .foregroundStyle(.primary)
            }

            Spacer()

            Picker("", selection: $viewMode) {
                ForEach(PeriodViewMode.allCases, id: \.self) { mode in
                    Text(LocalizedStringKey(mode.rawValue)).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 140)

            Spacer()

            Button("今天") {
                scrollToToday()
            }
            .foregroundStyle(.pink)
            .fontWeight(.medium)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    // MARK: - Weekday Header

    private var weekdayHeader: some View {
        HStack(spacing: 0) {
            ForEach(weekdaySymbols, id: \.self) { day in
                Text(day)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 8)
        .background(Color(.systemBackground))
    }

    // MARK: - Month Section

    private func monthSection(for month: Date) -> some View {
        let firstOfMonth = cal.date(from: cal.dateComponents([.year, .month], from: month))!

        return VStack(spacing: 0) {
            Text(monthTitle(for: firstOfMonth))
                .font(.title3)
                .fontWeight(.bold)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .id(firstOfMonth)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 4) {
                ForEach(Array(daysInMonth(for: firstOfMonth).enumerated()), id: \.offset) { _, date in
                    if let date {
                        dayCell(for: date)
                            .id(dayID(date))
                    } else {
                        Color.clear.frame(height: 56)
                    }
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 8)
        }
    }

    // MARK: - Day Cell

    private func dayCell(for date: Date) -> some View {
        let isToday = cal.isDateInToday(date)
        let dc = cal.dateComponents([.year, .month, .day], from: date)
        let isSelected = selectedDays.contains(dc)
        let isFuture = cal.startOfDay(for: date) > cal.startOfDay(for: Date())

        let canTap = !isFuture || isSelected || isNextToSelected(date)

        return Button {
            if canTap {
                toggleDay(dc)
            }
        } label: {
            VStack(spacing: 2) {
                if isToday {
                    Text("今天")
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                } else {
                    Color.clear.frame(height: 11)
                }

                // 日期數字
                Text("\(cal.component(.day, from: date))")
                    .font(.system(size: 15, weight: isSelected ? .bold : .regular))
                    .foregroundStyle(isSelected ? .pink : (isToday ? .pink : (isFuture ? .secondary : .primary)))

                // 圓圈
                ZStack {
                    if isSelected && !isFuture {
                        // 已過去的經期日：實心粉紅圈 + 打勾
                        Circle()
                            .fill(Color.pink)
                            .frame(width: 32, height: 32)
                        Image(systemName: "checkmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                    } else if isSelected && isFuture {
                        // 未來的經期日：粉紅虛線圈 + 打勾
                        Circle()
                            .strokeBorder(Color.pink, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
                            .frame(width: 32, height: 32)
                        Image(systemName: "checkmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.pink)
                    } else if isFuture {
                        // 未來未選取：淡灰圈
                        Circle()
                            .strokeBorder(Color(.systemGray5), lineWidth: 1)
                            .frame(width: 32, height: 32)
                    } else {
                        // 過去未選取：灰色空心圈
                        Circle()
                            .strokeBorder(Color(.systemGray4), lineWidth: 1.5)
                            .frame(width: 32, height: 32)
                    }
                }
            }
            .frame(height: 62)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Toggle

    private func toggleDay(_ dc: DateComponents) {
        if selectedDays.contains(dc) {
            selectedDays.remove(dc)
        } else {
            // 檢查前後 10 天內是否有已勾選的日期
            if hasNearbySelectedDay(dc) {
                // 附近有經期記錄，單勾一天
                selectedDays.insert(dc)
            } else {
                // 附近沒有經期記錄，連勾 5 天（可包含未來）
                guard let tappedDate = cal.date(from: dc) else { return }
                for i in 0..<5 {
                    if let date = cal.date(byAdding: .day, value: i, to: tappedDate) {
                        selectedDays.insert(cal.dateComponents([.year, .month, .day], from: date))
                    }
                }
            }
        }
    }

    /// 未來日期是否緊接在已勾選日期的後一天（確保連續）
    private func isNextToSelected(_ date: Date) -> Bool {
        guard let yesterday = cal.date(byAdding: .day, value: -1, to: date) else { return false }
        let yesterdayDC = cal.dateComponents([.year, .month, .day], from: yesterday)
        return selectedDays.contains(yesterdayDC)
    }

    /// 前後 10 天內是否有已選取的日期
    private func hasNearbySelectedDay(_ dc: DateComponents) -> Bool {
        guard let tappedDate = cal.date(from: dc) else { return false }
        for offset in -10...10 where offset != 0 {
            if let nearby = cal.date(byAdding: .day, value: offset, to: tappedDate) {
                let nearbyDC = cal.dateComponents([.year, .month, .day], from: nearby)
                if selectedDays.contains(nearbyDC) {
                    return true
                }
            }
        }
        return false
    }

    // MARK: - Load Existing

    private func loadExistingPeriodDays() {
        var days = Set<DateComponents>()
        for record in periods {
            let start = cal.startOfDay(for: record.startDate)
            let end: Date
            if let e = record.endDate {
                end = cal.startOfDay(for: e)
            } else if let lastLog = record.dayLogs.sorted(by: { $0.date < $1.date }).last {
                end = cal.startOfDay(for: lastLog.date)
            } else {
                end = start
            }

            var current = start
            while current <= end {
                days.insert(cal.dateComponents([.year, .month, .day], from: current))
                current = cal.date(byAdding: .day, value: 1, to: current)!
            }
        }
        selectedDays = days
        initialDays = days
    }

    // MARK: - Save

    private func savePeriod() {
        // 刪除所有舊經期記錄
        for record in periods {
            modelContext.delete(record)
        }

        // 將選取的日期排序後分組為連續區段
        let sortedDates = selectedDays.compactMap { cal.date(from: $0) }.sorted()
        guard !sortedDates.isEmpty else {
            try? modelContext.save()
            recalculate()
            return
        }

        var segments: [[Date]] = []
        var currentSegment: [Date] = [sortedDates[0]]

        for i in 1..<sortedDates.count {
            let prev = cal.startOfDay(for: sortedDates[i - 1])
            let curr = cal.startOfDay(for: sortedDates[i])
            let diff = cal.dateComponents([.day], from: prev, to: curr).day ?? 0
            if diff == 1 {
                currentSegment.append(sortedDates[i])
            } else {
                segments.append(currentSegment)
                currentSegment = [sortedDates[i]]
            }
        }
        segments.append(currentSegment)

        // 為每個連續區段建立 PeriodRecord
        for segment in segments {
            guard let first = segment.first, let last = segment.last else { continue }
            let startOfDay = cal.startOfDay(for: first)
            let endOfDay = cal.startOfDay(for: last)

            let record = PeriodRecord(startDate: startOfDay)
            record.endDate = endOfDay
            modelContext.insert(record)

            // 為每天建立 dayLog
            for date in segment {
                let day = cal.startOfDay(for: date)
                let dayLog = PeriodDayLog(date: day, flowIntensity: .medium, periodRecord: record)
                modelContext.insert(dayLog)
            }
        }

        try? modelContext.save()
        recalculate()
    }

    // MARK: - Year View

    private func yearSection(for year: Int) -> some View {
        VStack(spacing: 8) {
            Text("\(String(year))年")
                .font(.title2)
                .fontWeight(.bold)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 4)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 12) {
                ForEach(1...12, id: \.self) { month in
                    miniMonthView(year: year, month: month)
                        .id("year-\(year)-\(month)")
                }
            }
        }
    }

    private func miniMonthView(year: Int, month: Int) -> some View {
        let firstOfMonth = cal.date(from: DateComponents(year: year, month: month, day: 1))!
        let miniWeekdays = Calendar.current.veryShortWeekdaySymbols

        return VStack(spacing: 2) {
            Text("\(month)月")
                .font(.caption)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 2)

            // 迷你星期標題
            HStack(spacing: 0) {
                ForEach(miniWeekdays, id: \.self) { day in
                    Text(day)
                        .font(.system(size: 7))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            // 迷你日期格
            let days = daysInMonth(for: firstOfMonth)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 1) {
                ForEach(Array(days.enumerated()), id: \.offset) { _, date in
                    if let date {
                        miniDayCell(for: date)
                    } else {
                        Color.clear.frame(height: 14)
                    }
                }
            }
        }
        .padding(6)
        .background(Color(.systemGray6).opacity(0.5))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private func miniDayCell(for date: Date) -> some View {
        let isToday = cal.isDateInToday(date)
        let dc = cal.dateComponents([.year, .month, .day], from: date)
        let isSelected = selectedDays.contains(dc)
        let isFuture = cal.startOfDay(for: date) > cal.startOfDay(for: Date())

        return ZStack {
            if isSelected && !isFuture {
                Circle().fill(Color.pink).frame(width: 14, height: 14)
            } else if isSelected && isFuture {
                Circle()
                    .strokeBorder(Color.pink, style: StrokeStyle(lineWidth: 0.8, dash: [2, 1]))
                    .frame(width: 14, height: 14)
            } else if isToday {
                Circle().fill(Color.pink.opacity(0.2)).frame(width: 14, height: 14)
            }

            Text("\(cal.component(.day, from: date))")
                .font(.system(size: 8))
                .foregroundStyle(isSelected && !isFuture ? .white : (isToday ? .pink : .primary))
        }
        .frame(height: 14)
    }

    // MARK: - Scroll To Today

    private func scrollToToday() {
        if viewMode == .month {
            let todayID = dayID(Date())
            withAnimation {
                scrollProxy?.scrollTo(todayID, anchor: .center)
            }
        } else {
            let currentYear = cal.component(.year, from: Date())
            let currentMonth = cal.component(.month, from: Date())
            withAnimation {
                scrollProxy?.scrollTo("year-\(currentYear)-\(currentMonth)", anchor: .center)
            }
        }
    }

    // MARK: - Helpers

    private func isPredictedPeriodDay(_ date: Date) -> Bool {
        guard let predicted = cycleService.predictedNextPeriod,
              let avgPeriod = cycleService.averagePeriodLength else { return false }
        let predictedStart = cal.startOfDay(for: predicted)
        let predictedEnd = cal.date(byAdding: .day, value: Int(avgPeriod.rounded()) - 1, to: predictedStart)!
        let dayStart = cal.startOfDay(for: date)
        return dayStart >= predictedStart && dayStart <= predictedEnd
    }

    private func dayID(_ date: Date) -> String {
        let y = cal.component(.year, from: date)
        let m = cal.component(.month, from: date)
        let d = cal.component(.day, from: date)
        return "\(y)-\(m)-\(d)"
    }

    private func monthTitle(for firstOfMonth: Date) -> String {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("yyyyMMMM")
        return formatter.string(from: firstOfMonth)
    }

    private func daysInMonth(for firstOfMonth: Date) -> [Date?] {
        let range = cal.range(of: .day, in: .month, for: firstOfMonth)!
        let firstWeekday = cal.component(.weekday, from: firstOfMonth) - 1

        var days: [Date?] = Array(repeating: nil, count: firstWeekday)
        for day in range {
            if let date = cal.date(bySetting: .day, value: day, of: firstOfMonth) {
                days.append(date)
            }
        }
        return days
    }

    private func recalculate() {
        let descriptor = FetchDescriptor<PeriodRecord>(sortBy: [SortDescriptor(\.startDate)])
        guard let allPeriods = try? modelContext.fetch(descriptor) else { return }

        // 清除舊快取，先用演算法即時更新
        cycleService.llmPrediction = nil
        cycleService.predictionSource = String(localized: "演算法")
        cycleService.recalculatePredictions(from: allPeriods)

        print("📊 [儲存經期] 演算法即時更新完成，背景呼叫 LLM...")

        // 背景觸發 LLM 預測
        if MenstrualCycleSettings.useLLMPrediction, llmManager.currentService != nil {
            let symptomDescriptor = FetchDescriptor<DailySymptomLog>(sortBy: [SortDescriptor(\.date, order: .reverse)])
            let symptoms = (try? modelContext.fetch(symptomDescriptor)) ?? []

            Task { @MainActor in
                await cycleService.requestLLMPrediction(
                    periods: allPeriods,
                    symptoms: symptoms,
                    llmManager: llmManager
                )
            }
        }
    }
}
