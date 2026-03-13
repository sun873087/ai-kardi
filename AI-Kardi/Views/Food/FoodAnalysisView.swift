import SwiftUI
import SwiftData
import PhotosUI

struct FoodAnalysisView: View {

    @Environment(\.modelContext) private var modelContext
    @Environment(LLMServiceManager.self) private var llmManager

    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var selectedImageData: Data?

    @State private var showCamera = false
    @State private var isAnalyzing = false
    @State private var foodResult: FoodAnalysisResult?
    @State private var errorMessage: String?
    @State private var todayCalories: Double = 0

    private let foodAnalysisService = FoodAnalysisService()

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                TodayCalorieSummaryView()

                imageSection
                analyzeButtonSection

                if isAnalyzing {
                    ProgressView("正在分析食物...")
                        .padding()
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .padding()
                }

                if let foodResult {
                    if !foodResult.safeIsFood {
                        notFoodSection(foodResult.notFoodMessage ?? "照片中未偵測到食物，請拍攝食物照片。")
                    } else {
                        resultSection(foodResult)
                    }
                }
            }
            .padding()
        }
        .navigationTitle("食物分析")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    FoodHistoryView()
                } label: {
                    Image(systemName: "clock.arrow.circlepath")
                }
            }
        }
        .task {
            loadTodayCalories()
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker(imageData: $selectedImageData)
                .ignoresSafeArea()
                .onChange(of: selectedImageData) { _, newValue in
                    if newValue != nil {
                        foodResult = nil
                        errorMessage = nil
                    }
                }
        }
    }

    // MARK: - Image Section

    private var imageSection: some View {
        VStack(spacing: 16) {
            if let selectedImageData, let uiImage = UIImage(data: selectedImageData) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 300)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            } else {
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color(.systemGray6))
                    .frame(height: 200)
                    .overlay {
                        VStack(spacing: 8) {
                            Image(systemName: "camera.fill")
                                .font(.system(size: 40))
                                .foregroundStyle(.secondary)
                            Text("拍攝或選擇食物照片")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
            }

            HStack(spacing: 16) {
                PhotosPicker(
                    selection: $selectedPhotoItem,
                    matching: .images
                ) {
                    Label("選擇照片", systemImage: "photo.on.rectangle")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .onChange(of: selectedPhotoItem) { _, newItem in
                    Task {
                        if let data = try? await newItem?.loadTransferable(type: Data.self) {
                            selectedImageData = data
                            foodResult = nil
                            errorMessage = nil
                        }
                    }
                }

                Button {
                    showCamera = true
                } label: {
                    Label("拍照", systemImage: "camera.fill")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Analyze Button

    private var analyzeButtonSection: some View {
        Group {
            if selectedImageData != nil && foodResult == nil {
                if llmManager.currentService == nil {
                    Text("請先至設定頁面配置 LLM API 金鑰。")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }

                Button {
                    performAnalysis()
                } label: {
                    Label("分析食物", systemImage: "sparkles")
                        .frame(maxWidth: .infinity)
                        .padding()
                }
                .buttonStyle(.borderedProminent)
                .disabled(isAnalyzing || llmManager.currentService == nil)
            }
        }
    }

    // MARK: - Not Food Section

    private func notFoodSection(_ message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.largeTitle)
                .foregroundStyle(.orange)
            Text(message)
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button("重新選擇照片") {
                foodResult = nil
                selectedImageData = nil
                selectedPhotoItem = nil
            }
            .buttonStyle(.bordered)
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(Color.orange.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Result Section

    private func resultSection(_ result: FoodAnalysisResult) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("分析結果")
                .font(.headline)

            // Food items
            VStack(alignment: .leading, spacing: 8) {
                Label("食物項目", systemImage: "fork.knife")
                    .font(.subheadline)
                    .fontWeight(.semibold)

                ForEach(result.safeFoods, id: \.name) { food in
                    HStack {
                        Text(food.name)
                        Spacer()
                        Text("\(food.calories) 大卡")
                            .foregroundStyle(.secondary)
                    }
                    .font(.body)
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

            // Budget impact
            budgetImpactSection(mealCalories: result.safeTotalCalories)

            // Nutrition summary
            if let ns = result.nutritionSummary {
                VStack(alignment: .leading, spacing: 8) {
                    Label("營養素", systemImage: "chart.pie.fill")
                        .font(.subheadline)
                        .fontWeight(.semibold)

                    HStack {
                        nutritionPill("蛋白質", value: ns.totalProtein, unit: "g", color: .red)
                        nutritionPill("碳水", value: ns.totalCarbohydrates, unit: "g", color: .blue)
                        nutritionPill("脂肪", value: ns.totalFat, unit: "g", color: .yellow)
                        nutritionPill("纖維", value: ns.totalFiber, unit: "g", color: .green)
                    }
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }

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

            // Save button
            Button {
                saveRecord(result)
            } label: {
                Label("儲存紀錄", systemImage: "square.and.arrow.down")
                    .frame(maxWidth: .infinity)
                    .padding()
            }
            .buttonStyle(.borderedProminent)
            .tint(.green)
        }
    }

    // MARK: - Budget Impact

    private func budgetImpactSection(mealCalories: Int) -> some View {
        let target = DailyCalorieTargetSetting.target
        let afterMeal = todayCalories + Double(mealCalories)
        let remaining = Double(target) - afterMeal
        let isOver = remaining < 0
        let progressValue = min(afterMeal / Double(target), 1.0)

        return VStack(alignment: .leading, spacing: 8) {
            Label("預算影響", systemImage: "chart.bar.fill")
                .font(.subheadline)
                .fontWeight(.semibold)

            HStack(spacing: 4) {
                Text("已攝取 \(Int(todayCalories))")
                    .foregroundStyle(.secondary)
                Text("+")
                    .foregroundStyle(.secondary)
                Text("這餐 \(mealCalories)")
                    .foregroundStyle(.orange)
                Text("=")
                    .foregroundStyle(.secondary)
                Text("\(Int(afterMeal)) 大卡")
                    .fontWeight(.semibold)
                    .foregroundStyle(isOver ? .red : .primary)
            }
            .font(.caption)

            // Progress bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color(.systemGray5))
                        .frame(height: 8)

                    RoundedRectangle(cornerRadius: 4)
                        .fill(isOver ? Color.red : Color.orange)
                        .frame(width: geo.size.width * progressValue, height: 8)
                }
            }
            .frame(height: 8)

            HStack {
                Text("目標 \(target) 大卡")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(isOver ? "超出 \(Int(abs(remaining))) 大卡" : "剩餘 \(Int(remaining)) 大卡")
                    .font(.caption2)
                    .fontWeight(.medium)
                    .foregroundStyle(isOver ? .red : .green)
            }
        }
        .padding()
        .background(isOver ? Color.red.opacity(0.08) : Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay {
            if isOver {
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.red.opacity(0.3), lineWidth: 1)
            }
        }
    }

    private func nutritionPill(_ label: String, value: Double, unit: String, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(String(format: "%.1f", value))
                .font(.caption)
                .fontWeight(.bold)
            Text("\(label)")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(color.opacity(0.15))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Actions

    private func loadTodayCalories() {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: Date())
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!

        let descriptor = FetchDescriptor<FoodRecord>(
            predicate: #Predicate<FoodRecord> { record in
                record.createdAt >= startOfDay && record.createdAt < endOfDay
            }
        )

        let records = (try? modelContext.fetch(descriptor)) ?? []
        todayCalories = records.compactMap(\.estimatedCalories).reduce(0, +)
    }

    private func performAnalysis() {
        guard let imageData = selectedImageData,
              let service = llmManager.currentService else { return }

        isAnalyzing = true
        errorMessage = nil

        Task {
            do {
                // 壓縮圖片後送 LLM
                let processedData = ImageProcessingService.processForLLM(imageData) ?? imageData
                let result = try await foodAnalysisService.analyzeFood(
                    imageData: processedData,
                    using: service,
                    model: llmManager.currentModel
                )
                foodResult = result
            } catch {
                errorMessage = String(localized: "分析失敗：\(error.localizedDescription)")
            }
            isAnalyzing = false
        }
    }

    private func saveRecord(_ result: FoodAnalysisResult) {
        guard let imageData = selectedImageData else { return }

        let foodNames = result.safeFoods.map(\.name).joined(separator: "、")
        let jsonData = try? JSONEncoder().encode(result)
        let record = FoodRecord(
            imageData: imageData,
            analysisResult: foodNames + "\n" + result.safeMealAssessment,
            estimatedCalories: Double(result.safeTotalCalories),
            suggestions: result.safeSuggestions.joined(separator: "\n"),
            analysisJSON: jsonData
        )
        modelContext.insert(record)
        try? modelContext.save()

        // Refresh today's calories
        loadTodayCalories()

        // Reset state
        selectedPhotoItem = nil
        selectedImageData = nil
        foodResult = nil
    }
}

#Preview {
    NavigationStack {
        FoodAnalysisView()
    }
    .modelContainer(for: FoodRecord.self, inMemory: true)
    .environment(LLMServiceManager())
}
