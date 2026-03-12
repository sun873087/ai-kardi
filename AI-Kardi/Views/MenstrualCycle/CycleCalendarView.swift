import SwiftUI
import SwiftData

/// 單月月曆區塊，由 MenstrualCycleTabView 的 ForEach 呼叫
struct CycleCalendarMonthView: View {

    let month: Date
    @Binding var selectedDate: Date
    let onDateTap: (Date) -> Void
    var onPeriodDayTap: ((Date) -> Void)?

    @Query(sort: \PeriodRecord.startDate) private var periods: [PeriodRecord]
    @Query(sort: \DailySymptomLog.date) private var symptomLogs: [DailySymptomLog]

    @Environment(MenstrualCycleService.self) private var cycleService

    private let calendar = Calendar.current

    private var firstOfMonth: Date {
        calendar.date(from: calendar.dateComponents([.year, .month], from: month))!
    }

    private var monthTitle: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy年M月"
        formatter.locale = Locale(identifier: "zh_TW")
        return formatter.string(from: firstOfMonth)
    }

    var body: some View {
        VStack(spacing: 0) {
            // 月份標題
            Text(monthTitle)
                .font(.title3)
                .fontWeight(.bold)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .id(firstOfMonth)

            // 日期格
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
        let isToday = calendar.isDateInToday(date)
        let isFuture = calendar.startOfDay(for: date) > calendar.startOfDay(for: Date())
        let periodInfo = periodDayInfo(date)
        let isPeriodDay = periodInfo != nil
        let isPredicted = isPredictedPeriodDay(date)
        let isOvulationWindow = isOvulationDay(date)
        let isOvulationPeak = isOvulationPeakDay(date)
        // 未來的經期記錄天用虛線顯示
        let isFuturePeriod = isPeriodDay && isFuture

        return Button {
            selectedDate = date
            if isPeriodDay && !isFuturePeriod {
                onPeriodDayTap?(date)
            } else {
                onDateTap(date)
            }
        } label: {
            VStack(spacing: 1) {
                // 今天標籤
                if isToday {
                    Text("今天")
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                } else {
                    Color.clear.frame(height: 11)
                }

                ZStack(alignment: .top) {
                    // 背景圓
                    Group {
                        if isPeriodDay && !isFuturePeriod {
                            // 過去/今天的經期：實心粉紅
                            Circle()
                                .fill(Color.pink)
                                .frame(width: 40, height: 40)
                        } else if isFuturePeriod || isPredicted {
                            // 未來的經期記錄或預測：虛線圈
                            Circle()
                                .strokeBorder(Color.pink.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
                                .frame(width: 40, height: 40)
                        } else if isOvulationPeak {
                            // 排卵高峰日：紫色實線圈
                            Circle()
                                .strokeBorder(Color.purple, lineWidth: 2)
                                .frame(width: 40, height: 40)
                        } else if isOvulationWindow {
                            // 受孕窗口：紫色虛線圈
                            Circle()
                                .strokeBorder(Color.purple.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
                                .frame(width: 40, height: 40)
                        } else {
                            Color.clear.frame(width: 40, height: 40)
                        }
                    }
                    .overlay(alignment: .center) {
                        // 日期數字
                        Text("\(calendar.component(.day, from: date))")
                            .font(.system(size: 18, weight: isPeriodDay && !isFuturePeriod ? .bold : .regular))
                            .foregroundStyle(isPeriodDay && !isFuturePeriod ? .white : (isPeriodDay || isPredicted ? .pink : (isOvulationPeak || isOvulationWindow ? .purple : (isToday ? .pink : .primary))))
                    }
                    .overlay(alignment: .top) {
                        // 天數 badge（圓圈上方突出）— 只顯示在過去/今天
                        if let info = periodInfo, !isFuturePeriod {
                            Text("\(info.dayNumber)")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 18, height: 18)
                                .background(Circle().fill(Color.pink))
                                .overlay(Circle().stroke(Color(.systemBackground), lineWidth: 1.5))
                                .offset(y: -8)
                        } else if isOvulationPeak {
                            // 排卵高峰日 badge
                            Image(systemName: "star.fill")
                                .font(.system(size: 10))
                                .foregroundStyle(.white)
                                .frame(width: 18, height: 18)
                                .background(Circle().fill(Color.purple))
                                .overlay(Circle().stroke(Color(.systemBackground), lineWidth: 1.5))
                                .offset(y: -8)
                        }
                    }
                }
            }
            .frame(height: 56)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Data Helpers

    private struct PeriodDayInfo {
        let dayNumber: Int
    }

    private func periodDayInfo(_ date: Date) -> PeriodDayInfo? {
        let dayStart = calendar.startOfDay(for: date)
        for record in periods {
            let recordStart = calendar.startOfDay(for: record.startDate)
            let recordEnd: Date
            if let end = record.endDate {
                recordEnd = calendar.startOfDay(for: end)
            } else if let lastLog = record.dayLogs.sorted(by: { $0.date < $1.date }).last {
                recordEnd = calendar.startOfDay(for: lastLog.date)
            } else {
                recordEnd = recordStart
            }
            if dayStart >= recordStart && dayStart <= recordEnd {
                let dayNum = (calendar.dateComponents([.day], from: recordStart, to: dayStart).day ?? 0) + 1
                return PeriodDayInfo(dayNumber: dayNum)
            }
        }
        return nil
    }

    private func isPredictedPeriodDay(_ date: Date) -> Bool {
        let dayStart = calendar.startOfDay(for: date)
        // 預測經期只顯示在未來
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

    /// 是否在受孕窗口內（不含高峰日）
    private func isOvulationDay(_ date: Date) -> Bool {
        let dayStart = calendar.startOfDay(for: date)
        guard dayStart > calendar.startOfDay(for: Date()) else { return false }
        // 排除高峰日（高峰日單獨顯示虛線圈）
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

    /// 是否為排卵高峰日（受孕機率最高）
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

    static func dayID(_ date: Date) -> String {
        let c = Calendar.current
        let y = c.component(.year, from: date)
        let m = c.component(.month, from: date)
        let d = c.component(.day, from: date)
        return "\(y)-\(m)-\(d)"
    }

    private func dayID(_ date: Date) -> String {
        Self.dayID(date)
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
}
