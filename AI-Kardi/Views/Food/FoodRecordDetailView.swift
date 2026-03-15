import SwiftUI
import SwiftData

struct FoodRecordDetailView: View {

    let record: FoodRecord

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                imageSection

                if let result = record.decodedResult {
                    structuredResultView(result)
                } else {
                    fallbackView
                }

                dateSection
            }
            .padding()
        }
        .navigationTitle("食物紀錄")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Image

    private var imageSection: some View {
        Group {
            if let imageData = record.imageData, let uiImage = UIImage(data: imageData) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 300)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
        }
    }

    // MARK: - Structured Result (same as FoodAnalysisView)

    @ViewBuilder
    private func structuredResultView(_ result: FoodAnalysisResult) -> some View {
        // Food items
        VStack(alignment: .leading, spacing: 8) {
            Label("食物項目", systemImage: "fork.knife")
                .font(.subheadline)
                .fontWeight(.semibold)

            ForEach(result.safeFoods, id: \.name) { food in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(food.name)
                            .font(.body)
                        Text(food.estimatedWeight)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                    Spacer()
                    Text("\(food.calories) 大卡")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))

        // Total calories
        HStack {
            Label("估計總熱量", systemImage: "flame.fill")
                .font(.subheadline)
                .fontWeight(.semibold)
            Spacer()
            Text("\(result.safeTotalCalories) 大卡")
                .font(.title3)
                .fontWeight(.bold)
                .foregroundStyle(.orange)
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))

        // Nutrition summary
        VStack(alignment: .leading, spacing: 8) {
            Label("營養素", systemImage: "chart.pie.fill")
                .font(.subheadline)
                .fontWeight(.semibold)

            if let ns = result.nutritionSummary {
                HStack {
                    nutritionPill("蛋白質", value: ns.totalProtein, unit: "g", color: .red)
                    nutritionPill("碳水", value: ns.totalCarbohydrates, unit: "g", color: .blue)
                    nutritionPill("脂肪", value: ns.totalFat, unit: "g", color: .yellow)
                    nutritionPill("纖維", value: ns.totalFiber, unit: "g", color: .green)
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))

        // Suggestions
        if !result.safeSuggestions.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Label("建議", systemImage: "lightbulb.fill")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                ForEach(result.safeSuggestions, id: \.self) { suggestion in
                    HStack(alignment: .top) {
                        Text("•")
                        Text(suggestion)
                    }
                    .font(.body)
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }

        // Assessment
        if !result.safeMealAssessment.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Label("整體評價", systemImage: "star.fill")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                Text(result.safeMealAssessment)
                    .font(.body)
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }

    // MARK: - Fallback (for old records without JSON)

    private var fallbackView: some View {
        Group {
            if let calories = record.estimatedCalories {
                HStack {
                    Label("估計總熱量", systemImage: "flame.fill")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                    Spacer()
                    Text(String(format: String(localized: "%.0f 大卡"), calories))
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundStyle(.orange)
                }
                .padding()
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }

            if !record.analysisResult.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Label("分析結果", systemImage: "fork.knife")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                    Text(record.analysisResult)
                        .font(.body)
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }

            if !record.suggestions.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Label("建議", systemImage: "lightbulb.fill")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                    ForEach(record.suggestions.components(separatedBy: "\n"), id: \.self) { line in
                        if !line.isEmpty {
                            HStack(alignment: .top, spacing: 6) {
                                Text("•")
                                Text(line)
                            }
                            .font(.body)
                        }
                    }
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    // MARK: - Date

    private var dateSection: some View {
        Text(record.createdAt.formatted(date: .abbreviated, time: .shortened))
            .font(.caption)
            .foregroundStyle(.tertiary)
            .frame(maxWidth: .infinity)
    }

    // MARK: - Helpers

    private func nutritionPill(_ label: String, value: Double, unit: String, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(String(format: "%.1f", value))
                .font(.caption)
                .fontWeight(.bold)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(color.opacity(0.15))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

#Preview {
    NavigationStack {
        FoodRecordDetailView(
            record: FoodRecord(
                imageData: Data(),
                analysisResult: "白飯、滷肉、青菜\n均衡的一餐",
                estimatedCalories: 650,
                suggestions: "可增加蔬菜攝取量\n減少醬料使用"
            )
        )
    }
}
