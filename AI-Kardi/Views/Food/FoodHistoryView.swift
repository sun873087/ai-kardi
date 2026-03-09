import SwiftUI
import SwiftData

struct FoodHistoryView: View {

    @Query(sort: \FoodRecord.createdAt, order: .reverse)
    private var records: [FoodRecord]

    @Environment(\.modelContext) private var modelContext

    var body: some View {
        List {
            if records.isEmpty {
                ContentUnavailableView(
                    "尚無紀錄",
                    systemImage: "fork.knife",
                    description: Text("分析食物後可在此查看歷史紀錄。")
                )
            } else {
                ForEach(records) { record in
                    NavigationLink {
                        FoodRecordDetailView(record: record)
                    } label: {
                        foodRecordRow(record)
                    }
                }
                .onDelete(perform: deleteRecords)
            }
        }
        .navigationTitle("食物紀錄")
    }

    // MARK: - Row

    private func foodRecordRow(_ record: FoodRecord) -> some View {
        HStack(spacing: 12) {
            // Thumbnail
            if let uiImage = UIImage(data: record.imageData) {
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
                        Label(String(format: "%.0f 大卡", calories), systemImage: "flame.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                    Spacer()
                    Text(record.createdAt, style: .date)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: - Delete

    private func deleteRecords(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(records[index])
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
