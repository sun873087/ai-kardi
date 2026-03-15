import SwiftUI
import SwiftData
import Charts

struct CycleInsightsView: View {

    @Environment(MenstrualCycleService.self) private var cycleService
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \PeriodRecord.startDate, order: .reverse) private var periods: [PeriodRecord]
    @Query(sort: \DailySymptomLog.date, order: .reverse) private var symptomLogs: [DailySymptomLog]

    var body: some View {
        List {
            statsSection
            bbtChartSection
            historySection
        }
        .navigationTitle("週期統計")
    }

    // MARK: - Stats Section

    private var statsSection: some View {
        Section("摘要") {
            if let avgCycle = cycleService.averageCycleLength {
                LabeledContent("平均週期長度", value: String(localized: "\(Int(avgCycle.rounded())) 天"))
            }
            if let avgPeriod = cycleService.averagePeriodLength {
                LabeledContent("平均經期天數", value: String(localized: "\(Int(avgPeriod.rounded())) 天"))
            }
            LabeledContent("已記錄週期", value: String(localized: "\(periods.count) 次"))

            if let phase = cycleService.currentPhase {
                HStack {
                    Text("目前階段")
                    Spacer()
                    HStack(spacing: 4) {
                        Image(systemName: phase.icon)
                            .foregroundStyle(phase.color)
                        Text(phase.displayName)
                            .foregroundStyle(phase.color)
                    }
                }
            }
        }
    }

    // MARK: - BBT Chart

    private var bbtChartSection: some View {
        Section("基礎體溫趨勢") {
            let bbtData = symptomLogs
                .filter { $0.basalBodyTemperature != nil }
                .sorted { $0.date < $1.date }
                .suffix(30)

            if bbtData.isEmpty {
                Text("尚無基礎體溫記錄")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Chart(Array(bbtData), id: \.id) { log in
                    LineMark(
                        x: .value("日期", log.date, unit: .day),
                        y: .value("體溫", log.basalBodyTemperature ?? 0)
                    )
                    .foregroundStyle(.orange)

                    PointMark(
                        x: .value("日期", log.date, unit: .day),
                        y: .value("體溫", log.basalBodyTemperature ?? 0)
                    )
                    .foregroundStyle(.orange)
                    .symbolSize(20)
                }
                .chartYScale(domain: 35.5...37.5)
                .chartYAxis {
                    AxisMarks(values: [36.0, 36.5, 37.0]) { value in
                        AxisGridLine()
                        AxisValueLabel {
                            if let temp = value.as(Double.self) {
                                Text(String(format: "%.1f°", temp))
                                    .font(.caption2)
                            }
                        }
                    }
                }
                .frame(height: 150)
            }
        }
    }

    // MARK: - History Section

    private var historySection: some View {
        Section("歷史週期") {
            if periods.isEmpty {
                Text("尚無記錄")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(periods) { record in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(record.startDate.formatted(date: .abbreviated, time: .omitted))
                                .font(.subheadline)
                                .fontWeight(.medium)

                            if let end = record.endDate {
                                Text("→")
                                    .foregroundStyle(.secondary)
                                Text(end.formatted(date: .abbreviated, time: .omitted))
                                    .font(.subheadline)
                            } else {
                                Text("進行中")
                                    .font(.caption)
                                    .foregroundStyle(.red)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.red.opacity(0.1))
                                    .clipShape(Capsule())
                            }

                            Spacer()

                            Text("\(record.durationDays) 天")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        // 流量指示
                        if !record.dayLogs.isEmpty {
                            HStack(spacing: 4) {
                                ForEach(record.dayLogs.sorted(by: { $0.date < $1.date })) { log in
                                    Image(systemName: log.flowIntensity.icon)
                                        .font(.caption2)
                                        .foregroundStyle(log.flowIntensity.color)
                                }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }
}
