import SwiftUI
import SwiftData

struct FoodHistoryView: View {

    @Query(sort: \FoodRecord.createdAt, order: .reverse)
    private var records: [FoodRecord]

    @Environment(\.modelContext) private var modelContext

    private var groupedRecords: [(date: Date, records: [FoodRecord])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: records) { record in
            calendar.startOfDay(for: record.createdAt)
        }
        return grouped
            .map { (date: $0.key, records: $0.value.sorted { $0.createdAt > $1.createdAt }) }
            .sorted { $0.date > $1.date }
    }

    var body: some View {
        List {
            if records.isEmpty {
                ContentUnavailableView(
                    "尚無紀錄",
                    systemImage: "fork.knife",
                    description: Text("分析食物後可在此查看歷史紀錄。")
                )
            } else {
                ForEach(groupedRecords, id: \.date) { group in
                    Section {
                        ForEach(group.records) { record in
                            NavigationLink {
                                FoodRecordDetailView(record: record)
                            } label: {
                                foodRecordRow(record)
                            }
                        }
                        .onDelete { offsets in
                            deleteRecords(from: group.records, at: offsets)
                        }
                    } header: {
                        daySectionHeader(date: group.date, records: group.records)
                    }
                }
            }
        }
        .navigationTitle("食物紀錄")
    }

    // MARK: - Day Section Header

    private func daySectionHeader(date: Date, records: [FoodRecord]) -> some View {
        let totalCalories = records.compactMap(\.estimatedCalories).reduce(0, +)
        let isToday = Calendar.current.isDateInToday(date)
        let target = DailyCalorieTargetSetting.target

        return HStack {
            if isToday {
                Text("今天")
                    .fontWeight(.semibold)
            } else {
                Text(date, style: .date)
            }

            Spacer()

            Text("\(Int(totalCalories)) 大卡")
                .fontWeight(.medium)
                .foregroundStyle(.orange)

            if isToday {
                let remaining = Double(target) - totalCalories
                Text(remaining >= 0 ? "/ 剩餘 \(Int(remaining))" : "/ 超出 \(Int(abs(remaining)))")
                    .font(.caption)
                    .foregroundStyle(remaining >= 0 ? .green : .red)
            }
        }
    }

    // MARK: - Row

    private func foodRecordRow(_ record: FoodRecord) -> some View {
        HStack(spacing: 12) {
            // Thumbnail
            if let imageData = record.imageData, let uiImage = UIImage(data: imageData) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 60, height: 60)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(.systemGray5))
                    .frame(width: 60, height: 60)
                    .overlay {
                        Image(systemName: "photo")
                            .foregroundStyle(.secondary)
                    }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(record.analysisResult.isEmpty ? "未分析" : record.analysisResult)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .lineLimit(2)

                HStack {
                    if let calories = record.estimatedCalories {
                        Label(String(format: String(localized: "%.0f 大卡"), calories), systemImage: "flame.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                    Spacer()
                    Text(record.createdAt, style: .time)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: - Delete

    private func deleteRecords(from groupRecords: [FoodRecord], at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(groupRecords[index])
        }
        try? modelContext.save()
    }
}

#Preview {
    NavigationStack {
        FoodHistoryView()
    }
    .modelContainer(for: FoodRecord.self, inMemory: true)
}
