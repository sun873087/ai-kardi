import SwiftUI
import SwiftData

private enum CycleViewMode: String, CaseIterable {
    case month = "個月"
    case year = "年份"
}

struct MenstrualCycleTabView: View {

    @Environment(MenstrualCycleService.self) private var cycleService
    @Environment(LLMServiceManager.self) private var llmManager
    @Environment(\.modelContext) private var modelContext

    @State private var viewModel = MenstrualCycleViewModel()
    @State private var scrollProxy: ScrollViewProxy?
    @State private var needsScrollToToday = true
    @State private var viewMode: CycleViewMode = .month

    @Query(sort: \PeriodRecord.startDate) private var periods: [PeriodRecord]
    @Query(sort: \DailySymptomLog.date, order: .reverse) private var recentSymptoms: [DailySymptomLog]

    private let calendar = Calendar.current
    private let weekdaySymbols = Calendar.current.veryShortWeekdaySymbols

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                // 固定：狀態列 + 分段選擇器 + 今天
                HStack {
                    // 左：階段 + 受孕
                    HStack(spacing: 10) {
                        if let phase = cycleService.currentPhase {
                            HStack(spacing: 4) {
                                Image(systemName: phase.icon)
                                    .foregroundStyle(phase.color)
                                Text(phase.displayName)
                                    .fontWeight(.semibold)
                                    .foregroundStyle(phase.color)
                            }
                        }
                        HStack(spacing: 4) {
                            Image(systemName: "heart.circle.fill")
                                .foregroundStyle(.purple)
                            Text("受孕")
                                .fontWeight(.semibold)
                                .foregroundStyle(.purple)
                        }
                    }
                    .font(.subheadline)

                    Spacer()

                    // 中：分段選擇器
                    Picker("", selection: $viewMode) {
                        ForEach(CycleViewMode.allCases, id: \.self) { mode in
                            Text(LocalizedStringKey(mode.rawValue)).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 140)

                    Spacer()

                    // 右：今天
                    Button("今天") {
                        scrollToToday()
                    }
                    .font(.subheadline)
                    .foregroundStyle(.pink)
                    .fontWeight(.medium)
                }
                .padding(.horizontal)
                .padding(.vertical, 8)

                // 算法參數顯示
                algorithmInfo

                if viewMode == .month {
                    // 固定：星期標題列
                    weekdayHeader

                    // 可滾動：月曆內容
                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(spacing: 0) {
                                ForEach(months, id: \.self) { month in
                                    CycleCalendarMonthView(
                                        month: month,
                                        selectedDate: $viewModel.selectedDate,
                                        onDateTap: { date in
                                            viewModel.selectedDate = date
                                        },
                                        onPeriodDayTap: { date in
                                            viewModel.selectedDate = date
                                            viewModel.showSymptomSheet = true
                                        }
                                    )
                                }

                                // 底部留白給浮動按鈕
                                Color.clear.frame(height: 80)
                            }
                        }
                        .onAppear {
                            scrollProxy = proxy
                            scrollToTodayIfNeeded(proxy: proxy)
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

                                Color.clear.frame(height: 80)
                            }
                            .padding(.horizontal, 8)
                        }
                        .onAppear {
                            scrollProxy = proxy
                            let currentYear = calendar.component(.year, from: Date())
                            let currentMonth = calendar.component(.month, from: Date())
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                                proxy.scrollTo("cyear-\(currentYear)-\(currentMonth)", anchor: .center)
                            }
                        }
                    }
                }
            }

            // 底部浮動按鈕
            floatingButtons
        }
        .navigationBarHidden(true)
        .fullScreenCover(isPresented: $viewModel.showPeriodLoggingSheet) {
            PeriodLoggingSheet(selectedDate: viewModel.selectedDate)
        }
        .onChange(of: viewModel.showPeriodLoggingSheet) { _, isShowing in
            if !isShowing {
                viewModel.recalculateWithLLM(context: modelContext, cycleService: cycleService, llmManager: llmManager)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    let todayID = CycleCalendarMonthView.dayID(Date())
                    scrollProxy?.scrollTo(todayID, anchor: .center)
                }
            }
        }
        .sheet(isPresented: $viewModel.showSymptomSheet) {
            DailySymptomSheet(selectedDate: viewModel.selectedDate)
        }
        .sheet(isPresented: $viewModel.showAIAnalysis) {
            CycleAIAnalysisSheet()
        }
        .onAppear {
            viewModel.recalculate(context: modelContext, cycleService: cycleService)
        }
    }

    // MARK: - Scroll

    private func scrollToToday() {
        if viewMode == .month {
            let todayID = CycleCalendarMonthView.dayID(Date())
            withAnimation {
                scrollProxy?.scrollTo(todayID, anchor: .center)
            }
        } else {
            let currentYear = calendar.component(.year, from: Date())
            let currentMonth = calendar.component(.month, from: Date())
            withAnimation {
                scrollProxy?.scrollTo("cyear-\(currentYear)-\(currentMonth)", anchor: .center)
            }
        }
    }

    private func scrollToTodayIfNeeded(proxy: ScrollViewProxy) {
        guard needsScrollToToday else { return }
        let todayID = CycleCalendarMonthView.dayID(Date())
        for delay in [0.1, 0.3, 0.6] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                proxy.scrollTo(todayID, anchor: .center)
            }
        }
        needsScrollToToday = false
    }

    // MARK: - Months / Years

    private var months: [Date] {
        let now = Date()
        return (-12...12).compactMap { offset in
            calendar.date(byAdding: .month, value: offset, to: now)
        }
    }

    private var years: [Int] {
        let currentYear = calendar.component(.year, from: Date())
        return Array((currentYear - 1)...(currentYear + 1))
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
                        .id("cyear-\(year)-\(month)")
                }
            }
        }
    }

    private func miniMonthView(year: Int, month: Int) -> some View {
        let firstOfMonth = calendar.date(from: DateComponents(year: year, month: month, day: 1))!
        let miniWeekdays = Calendar.current.veryShortWeekdaySymbols

        return VStack(spacing: 2) {
            Text("\(month)月")
                .font(.caption)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 2)

            HStack(spacing: 0) {
                ForEach(miniWeekdays, id: \.self) { day in
                    Text(day)
                        .font(.system(size: 7))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }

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
        let isToday = calendar.isDateInToday(date)
        let isPeriod = isPeriodDay(date)
        let isFuture = calendar.startOfDay(for: date) > calendar.startOfDay(for: Date())
        let isPredicted = isPredictedDay(date)
        let isOvulPeak = isOvulationPeakDay(date)
        let isOvulWindow = isOvulationDay(date)

        return ZStack {
            if isPeriod && !isFuture {
                Circle().fill(Color.pink).frame(width: 14, height: 14)
            } else if (isPeriod && isFuture) || isPredicted {
                Circle()
                    .strokeBorder(Color.pink, style: StrokeStyle(lineWidth: 0.8, dash: [2, 1]))
                    .frame(width: 14, height: 14)
            } else if isOvulPeak {
                Circle()
                    .strokeBorder(Color.purple, lineWidth: 1)
                    .frame(width: 14, height: 14)
            } else if isOvulWindow {
                Circle()
                    .strokeBorder(Color.purple.opacity(0.5), style: StrokeStyle(lineWidth: 0.8, dash: [2, 1]))
                    .frame(width: 14, height: 14)
            } else if isToday {
                Circle().fill(Color.pink.opacity(0.2)).frame(width: 14, height: 14)
            }

            Text("\(calendar.component(.day, from: date))")
                .font(.system(size: 8))
                .foregroundStyle(isPeriod && !isFuture ? .white : (isOvulPeak || isOvulWindow ? .purple : (isToday ? .pink : .primary)))
        }
        .frame(height: 14)
    }

    // MARK: - Mini Day Helpers

    private func isPeriodDay(_ date: Date) -> Bool {
        let dayStart = calendar.startOfDay(for: date)
        for record in periods {
            let recordStart = calendar.startOfDay(for: record.startDate)
            let recordEnd: Date
            if let end = record.endDate {
                recordEnd = calendar.startOfDay(for: end)
            } else {
                recordEnd = recordStart
            }
            if dayStart >= recordStart && dayStart <= recordEnd {
                return true
            }
        }
        return false
    }

    private func isPredictedDay(_ date: Date) -> Bool {
        let dayStart = calendar.startOfDay(for: date)
        guard dayStart > calendar.startOfDay(for: Date()) else { return false }
        for interval in cycleService.predictedPeriods {
            let start = calendar.startOfDay(for: interval.start)
            let end = calendar.startOfDay(for: interval.end)
            if dayStart >= start && dayStart <= end {
                return true
            }
        }
        return false
    }

    private func isOvulationDay(_ date: Date) -> Bool {
        let dayStart = calendar.startOfDay(for: date)
        guard dayStart > calendar.startOfDay(for: Date()) else { return false }
        if isOvulationPeakDay(date) { return false }
        for window in cycleService.ovulationWindows {
            let start = calendar.startOfDay(for: window.start)
            let end = calendar.startOfDay(for: window.end)
            if dayStart >= start && dayStart <= end {
                return true
            }
        }
        return false
    }

    private func isOvulationPeakDay(_ date: Date) -> Bool {
        let dayStart = calendar.startOfDay(for: date)
        guard dayStart > calendar.startOfDay(for: Date()) else { return false }
        for peakDate in cycleService.ovulationPeakDates {
            if calendar.isDate(dayStart, inSameDayAs: peakDate) {
                return true
            }
        }
        return false
    }

    private func daysInMonth(for firstOfMonth: Date) -> [Date?] {
        let range = calendar.range(of: .day, in: .month, for: firstOfMonth)!
        let firstWeekday = calendar.component(.weekday, from: firstOfMonth) - 1
        var days: [Date?] = Array(repeating: nil, count: firstWeekday)
        for day in range {
            if let date = calendar.date(bySetting: .day, value: day, of: firstOfMonth) {
                days.append(date)
            }
        }
        return days
    }

    // MARK: - Algorithm Info

    private var algorithmInfo: some View {
        let engine = CyclePredictionEngine()
        let cycleLen = cycleService.averageCycleLength
        let periodLen = cycleService.averagePeriodLength
        let lutealDays: Int? = if let llm = cycleService.llmPrediction, !llm.isExpired {
            llm.predictedLutealPhase
        } else {
            cycleLen.map { engine.lutealPhaseLength(cycleLength: $0) }
        }
        let ageText = cycleService.userAge.map { String(localized: "\($0) 歲") } ?? "--"
        let cycleText = cycleLen.map { String(localized: "\(Int($0.rounded())) 天") } ?? "--"
        let periodText = periodLen.map { String(localized: "\(Int($0.rounded())) 天") } ?? "--"
        let lutealText = lutealDays.map { String(localized: "\($0) 天") } ?? "--"
        let sourceText = cycleService.predictionSource
        let isAI = sourceText == String(localized: "AI 預測")

        return VStack(spacing: 2) {
            HStack(spacing: 8) {
                Text("週期 \(cycleText)")
                Text("|")
                Text("經期 \(periodText)")
                Text("|")
                Text("黃體期 \(lutealText)")
                Text("|")
                Text("年齡 \(ageText)")
            }

            HStack(spacing: 4) {
                Image(systemName: isAI ? "brain" : "function")
                    .font(.system(size: 8))
                Text(sourceText)
                if isAI, let confidence = cycleService.llmPrediction?.confidence {
                    Text("(\(String(format: "%.0f%%", confidence * 100)))")
                }
            }
            .foregroundStyle(isAI ? .purple : .secondary)
        }
        .font(.system(size: 10))
        .foregroundStyle(.secondary)
        .padding(.bottom, 4)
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


    // MARK: - Floating Buttons

    private var floatingButtons: some View {
        HStack(spacing: 12) {
            Button {
                viewModel.selectedDate = Date()
                viewModel.showPeriodLoggingSheet = true
            } label: {
                Label(ongoingPeriodText, systemImage: "drop.fill")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(Capsule().fill(.pink))
            }

            // AI 分析
            Button {
                viewModel.showAIAnalysis = true
            } label: {
                Image(systemName: "sparkles")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.purple)
                    .padding(12)
                    .background(Circle().fill(Color(.systemGray6)))
            }
        }
        .padding(.bottom, 16)
        .shadow(color: .black.opacity(0.1), radius: 8, y: 4)
    }

    private var ongoingPeriodText: String {
        String(localized: "更改經期")
    }
}
