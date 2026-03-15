import SwiftUI
import SwiftData
import PhotosUI

struct AIChatView: View {

    @Environment(\.modelContext) private var modelContext
    @Environment(LLMServiceManager.self) private var llmManager
    @Environment(HealthKitService.self) private var healthKitService
    @Environment(MenstrualCycleService.self) private var cycleService

    @Query(sort: \ChatMessage.createdAt) private var allMessages: [ChatMessage]

    @State private var inputText = ""
    @State private var isSending = false
    @State private var errorMessage: String?
    @State private var showClearConfirm = false
    @State private var scrollTarget: UUID?
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var attachedImageData: Data?
    @State private var showCamera = false
    @State private var showPhotoPicker = false

    @AppStorage("menstrualCycle_isEnabled") private var isCycleEnabled = false

    private var suggestedQuestions: [String] {
        var questions = [
            String(localized: "根據我最近的健康數據，有什麼需要注意的？"),
            String(localized: "我的飲食習慣有什麼可以改善的？"),
            String(localized: "請分析我最近的運動量是否足夠"),
            String(localized: "我最近的睡眠品質如何？"),
        ]
        if isCycleEnabled {
            questions.append(String(localized: "我目前的經期狀況正常嗎？"))
        }
        return questions
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    if allMessages.isEmpty && !isSending {
                        suggestedQuestionsView
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(allMessages) { message in
                                ChatBubbleView(message: message)
                                    .id(message.id)
                            }

                            if isSending {
                                HStack {
                                    ProgressView()
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 10)
                                        .background(Color(.systemGray6), in: RoundedRectangle(cornerRadius: 16))
                                    Spacer()
                                }
                                .id("loading")
                            } else if let lastMsg = allMessages.last,
                                      lastMsg.role == "assistant" {
                                let suggestions = lastMsg.parsedSuggestions.isEmpty
                                    ? Self.parseSuggestions(from: lastMsg.content).suggestions
                                    : lastMsg.parsedSuggestions
                                if !suggestions.isEmpty {
                                    followUpSuggestionsView(suggestions)
                                        .id("suggestions")
                                }
                            }
                        }
                        .padding()
                    }
                }
                .onChange(of: scrollTarget) { _, target in
                    guard let target else { return }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        withAnimation(.easeOut(duration: 0.3)) {
                            proxy.scrollTo(target, anchor: .bottom)
                        }
                    }
                }
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding(.horizontal)
            }

            inputBar
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showClearConfirm = true
                } label: {
                    Image(systemName: "trash")
                }
                .disabled(allMessages.isEmpty)
                .confirmationDialog(String(localized: "確定要清除所有對話嗎？"), isPresented: $showClearConfirm) {
                    Button(String(localized: "清除"), role: .destructive) {
                        clearAllMessages()
                    }
                }
            }
        }
    }

    // MARK: - Suggested Questions

    private var suggestedQuestionsView: some View {
        VStack(spacing: 16) {
            Spacer()

            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)

            Text("AI 健康問答")
                .font(.title3)
                .fontWeight(.semibold)

            Text("根據你的健康數據，AI 可以為你提供個人化的健康建議")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            VStack(spacing: 10) {
                ForEach(Array(suggestedQuestions.enumerated()), id: \.element) { _, question in
                    Button {
                        sendMessage(question)
                    } label: {
                        HStack {
                            Text(question)
                                .font(.subheadline)
                                .multilineTextAlignment(.leading)
                                .foregroundStyle(.primary)
                            Spacer()
                            Image(systemName: "arrow.up.circle.fill")
                                .foregroundStyle(Color.accentColor)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(Color(.systemGray6), in: RoundedRectangle(cornerRadius: 12))
                    }
                    .disabled(llmManager.currentService == nil || isSending)
                }
            }
            .padding(.horizontal)

            if llmManager.currentService == nil {
                Text("請先至設定頁面配置 LLM API 金鑰")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            Spacer()
        }
    }

    // MARK: - Follow-up Suggestions

    private func followUpSuggestionsView(_ suggestions: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(suggestions, id: \.self) { question in
                Button {
                    sendMessage(question)
                } label: {
                    HStack(spacing: 6) {
                        Text(question)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.leading)
                        Spacer()
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.caption)
                            .foregroundStyle(Color.accentColor)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(Color(.systemGray6), in: RoundedRectangle(cornerRadius: 12))
                }
                .disabled(llmManager.currentService == nil || isSending)
            }
        }
    }

    // MARK: - Input Bar

    private var inputBar: some View {
        VStack(spacing: 0) {
            // 圖片預覽
            if let imageData = attachedImageData,
               let uiImage = UIImage(data: imageData) {
                HStack {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFit()
                        .frame(height: 80)
                        .clipShape(RoundedRectangle(cornerRadius: 8))

                    Button {
                        attachedImageData = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }

                    Spacer()
                }
                .padding(.horizontal)
                .padding(.top, 8)
            }

            HStack(spacing: 8) {
                // 附加圖片按鈕（選單：相簿 / 相機）
                Menu {
                    Button {
                        showPhotoPicker = true
                    } label: {
                        Label(String(localized: "從相簿選擇"), systemImage: "photo.on.rectangle")
                    }

                    Button {
                        showCamera = true
                    } label: {
                        Label(String(localized: "拍照"), systemImage: "camera")
                    }
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                        .foregroundStyle(Color.accentColor)
                }
                .disabled(isSending)

                TextField(String(localized: "輸入健康相關問題..."), text: $inputText, axis: .vertical)
                    .lineLimit(1...5)
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color(.systemGray6), in: RoundedRectangle(cornerRadius: 20))
                    .submitLabel(.send)
                    .onSubmit {
                        submitInput()
                    }

                Button {
                    submitInput()
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.title2)
                        .foregroundStyle(canSend ? Color.accentColor : Color.secondary)
                }
                .disabled(!canSend)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
        .background(.bar)
        .photosPicker(isPresented: $showPhotoPicker, selection: $selectedPhotoItem, matching: .images)
        .onChange(of: selectedPhotoItem) { _, newItem in
            Task {
                if let data = try? await newItem?.loadTransferable(type: Data.self) {
                    attachedImageData = ImageProcessingService.processForLLM(data) ?? data
                }
                selectedPhotoItem = nil
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker(imageData: $attachedImageData)
        }
    }

    private var canSend: Bool {
        let hasText = !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasImage = attachedImageData != nil
        return (hasText || hasImage) && !isSending && llmManager.currentService != nil
    }

    private func submitInput() {
        let text = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty || attachedImageData != nil else { return }
        guard !isSending else { return }
        let imageData = attachedImageData
        inputText = ""
        attachedImageData = nil
        sendMessage(text, imageData: imageData)
    }

    // MARK: - Send Message

    private func sendMessage(_ text: String, imageData: Data? = nil) {
        guard let service = llmManager.currentService else { return }
        guard !isSending else { return }

        isSending = true
        errorMessage = nil

        // Capture current messages for history, stripping [SUGGESTIONS] blocks
        let maxHistory = ChatHistoryCountSetting.count - 1
        let historyMessages = Array(allMessages.suffix(maxHistory)).map {
            (role: $0.role, content: Self.parseSuggestions(from: $0.content).content)
        }
        let providerName = llmManager.currentProvider.displayName
        let model = llmManager.currentModel

        // Save user message
        let userMsg = ChatMessage(
            role: "user",
            content: text,
            provider: providerName,
            imageData: imageData
        )
        modelContext.insert(userMsg)
        try? modelContext.save()

        scrollTarget = userMsg.id

        Task {
            do {
                let healthContext = await buildHealthContext()
                let systemPrompt = AIChatQAPrompt.buildSystemPrompt(healthContext: healthContext)

                var llmMessages: [LLMChatMessage] = [
                    LLMChatMessage(role: .system, text: systemPrompt)
                ]

                // Add chat history (captured before insert)
                for msg in historyMessages {
                    let role: LLMRole = msg.role == "user" ? .user : .assistant
                    llmMessages.append(LLMChatMessage(role: role, text: msg.content))
                }

                // Add current user message (with optional image)
                let hasImage = imageData != nil
                if let imageData {
                    let userContent: [LLMContent] = [
                        .text(text.isEmpty ? String(localized: "請分析這張圖片中的健康相關資訊。") : text),
                        .imageData(imageData, mimeType: "image/jpeg")
                    ]
                    llmMessages.append(LLMChatMessage(role: .user, content: userContent))
                } else {
                    llmMessages.append(LLMChatMessage(role: .user, text: text))
                }

                let request = LLMRequest(
                    messages: llmMessages,
                    model: model,
                    temperature: 0.7
                )

                let response = hasImage
                    ? try await service.sendVisionRequest(request)
                    : try await service.sendRequest(request)

                let (cleanContent, suggestions) = Self.parseSuggestions(from: response.content)

                let assistantMsg = ChatMessage(
                    role: "assistant",
                    content: cleanContent,
                    provider: providerName,
                    suggestedQuestions: suggestions.joined(separator: "|")
                )
                modelContext.insert(assistantMsg)
                try? modelContext.save()

                scrollTarget = assistantMsg.id
            } catch {
                errorMessage = String(localized: "發送失敗：\(error.localizedDescription)")
            }

            isSending = false
        }
    }

    // MARK: - Build Health Context

    private func buildHealthContext() async -> String {
        var context = ""
        let calendar = Calendar.current
        let now = Date()
        let startDate = calendar.date(byAdding: .day, value: -7, to: now) ?? now

        let formatter = DateFormatter()
        formatter.dateFormat = "M/d (E)"
        formatter.locale = Locale(identifier: "zh_TW")

        // 1. HealthKit data
        if healthKitService.isAuthorized {
            let dateRange = DateInterval(start: startDate, end: now)
            let metricsData = await healthKitService.fetchEnabledMetrics(for: dateRange)
            let enabledMetrics = HealthMetricSettings.enabledMetrics

            for metric in enabledMetrics {
                guard let metricData = metricsData[metric] else { continue }
                let validData = metric == .steps ? metricData : metricData.filter { $0.value > 0 }
                guard !validData.isEmpty else { continue }

                context += "## \(metric.displayName)\n"
                for day in validData {
                    context += "- \(formatter.string(from: day.date))：\(metric.formatValue(day.value)) \(metric.unit)\n"
                }
                let avg = validData.map(\.value).reduce(0, +) / Double(validData.count)
                context += "- \(String(localized: "平均"))：\(metric.formatValue(avg)) \(metric.unit)/\(String(localized: "天"))\n\n"
            }

            // Blood pressure
            if HealthMetricSettings.isEnabled(.bloodPressure) {
                if let bpData = try? await healthKitService.fetchBloodPressure(for: DateInterval(start: startDate, end: now)),
                   !bpData.isEmpty {
                    context += "## \(String(localized: "血壓"))（\(String(localized: "收縮壓"))/\(String(localized: "舒張壓"))）\n"
                    for day in bpData {
                        context += "- \(formatter.string(from: day.date))：\(Int(day.systolic))/\(Int(day.diastolic)) mmHg\n"
                    }
                    context += "\n"
                }
            }
        }

        // 2. Food records
        let foodStart = startDate
        let foodEnd = now
        let foodDescriptor = FetchDescriptor<FoodRecord>(
            predicate: #Predicate<FoodRecord> { record in
                record.createdAt >= foodStart && record.createdAt <= foodEnd
            },
            sortBy: [SortDescriptor(\.createdAt)]
        )
        if let foods = try? modelContext.fetch(foodDescriptor), !foods.isEmpty {
            context += "## \(String(localized: "近期飲食紀錄"))（\(foods.count) \(String(localized: "筆"))）\n"
            for food in foods {
                let dateStr = formatter.string(from: food.createdAt)
                let cal = food.estimatedCalories.map { "\(Int($0)) kcal" } ?? String(localized: "未知熱量")
                context += "- \(dateStr)：\(cal) — \(food.analysisResult.prefix(80))\n"
            }
            context += "\n"
        }

        // 3. Latest health report abnormal items
        let reportDescriptor = FetchDescriptor<HealthReport>(
            sortBy: [SortDescriptor(\.reportDate, order: .reverse)]
        )
        if let reports = try? modelContext.fetch(reportDescriptor),
           let latestReport = reports.first {
            let abnormalItems = latestReport.items.filter { $0.status != .normal }
            if !abnormalItems.isEmpty {
                context += "## \(String(localized: "健檢異常項目"))\n"
                for item in abnormalItems {
                    let statusText: String
                    switch item.status {
                    case .normal: statusText = String(localized: "正常")
                    case .abnormalHigh: statusText = String(localized: "偏高")
                    case .abnormalLow: statusText = String(localized: "偏低")
                    case .critical: statusText = String(localized: "危急")
                    }
                    context += "- \(item.itemName)：\(item.valueString) \(item.unit)（\(statusText)，\(String(localized: "參考"))：\(item.referenceRange)）\n"
                }
                context += "\n"
            }
        }

        // 4. Menstrual cycle data
        if let cycleSection = CycleAwarePrompt.buildCycleDataSummary(cycleService: cycleService) {
            context += cycleSection + "\n"
        }

        // 5. Water intake
        if HealthMetricSettings.isEnabled(.dietaryWater) {
            let waterTarget = DailyWaterTargetSetting.target
            context += "## \(String(localized: "水分攝取目標"))：\(waterTarget) mL/\(String(localized: "天"))\n\n"
        }

        if context.isEmpty {
            context = String(localized: "（目前無可用的健康數據）")
        }

        return context
    }

    // MARK: - Parse Suggestions

    /// 從 AI 回覆中解析 [SUGGESTIONS]...[/SUGGESTIONS] 區塊
    /// 寬容解析：支援有/無結尾標記、大小寫不敏感
    static func parseSuggestions(from text: String) -> (content: String, suggestions: [String]) {
        // 嘗試找 [SUGGESTIONS] 開頭（不分大小寫）
        guard let startRange = text.range(of: "[SUGGESTIONS]", options: .caseInsensitive) else {
            return (text, [])
        }

        let content = text[text.startIndex..<startRange.lowerBound]
            .trimmingCharacters(in: .whitespacesAndNewlines)

        // 嘗試找 [/SUGGESTIONS] 結尾；若無，取到文末
        let afterStart = text[startRange.upperBound...]
        let suggestionsText: String
        if let endRange = afterStart.range(of: "[/SUGGESTIONS]", options: .caseInsensitive) {
            suggestionsText = String(afterStart[afterStart.startIndex..<endRange.lowerBound])
        } else {
            suggestionsText = String(afterStart)
        }

        let suggestions = suggestionsText
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .map { line -> String in
                // 移除 "- "、"* "、"• "、"1. " 等前綴
                if line.hasPrefix("- ") { return String(line.dropFirst(2)) }
                if line.hasPrefix("* ") { return String(line.dropFirst(2)) }
                if line.hasPrefix("• ") { return String(line.dropFirst(2)) }
                if let match = line.range(of: #"^\d+[\.\)]\s*"#, options: .regularExpression) {
                    return String(line[match.upperBound...])
                }
                return line
            }
            .filter { !$0.isEmpty }

        return (content, suggestions)
    }

    // MARK: - Clear

    private func clearAllMessages() {
        for message in allMessages {
            modelContext.delete(message)
        }
        try? modelContext.save()
    }
}

#Preview {
    NavigationStack {
        AIChatView()
    }
    .modelContainer(for: [ChatMessage.self, FoodRecord.self, HealthReport.self], inMemory: true)
    .environment(LLMServiceManager())
    .environment(HealthKitService())
    .environment(MenstrualCycleService())
}
