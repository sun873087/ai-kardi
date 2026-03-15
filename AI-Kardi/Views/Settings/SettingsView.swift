import SwiftUI
import SwiftData

struct SettingsView: View {

    @Environment(LLMServiceManager.self) private var llmManager
    @Environment(HealthKitService.self) private var healthKitService
    @Environment(\.modelContext) private var modelContext

    @State private var viewModel: SettingsViewModel?
    @State private var selectedProvider: LLMProviderType = .openAI
    @State private var apiKeys: [LLMProviderType: String] = [:]
    @State private var selectedModel: String = ""
    @State private var customModelText: String = ""
    @State private var useCustomModel: Bool = false

    @State private var isTestingConnection = false
    @State private var connectionTestResult: String?
    @State private var connectionTestSuccess = false

    @State private var isTestingVision = false
    @State private var visionTestResult: String?
    @State private var visionTestSuccess = false

    @State private var healthKitError: String?
    #if DEBUG
    @State private var showSeedConfirm = false
    @State private var showClearConfirm = false
    #endif
    @State private var timeoutSeconds: Double = LLMTimeoutSetting.interval
    @State private var calorieTarget: Int = DailyCalorieTargetSetting.target
    @State private var waterTarget: Int = DailyWaterTargetSetting.target
    @State private var chatRetentionDays: Int = ChatHistoryRetentionSetting.days
    @State private var chatHistoryCount: Int = ChatHistoryCountSetting.count
    @State private var showClearChatConfirm = false
    @State private var metricToggles: [HealthMetric: Bool] = [:]

    /// 偵測是否有同步資料但缺少 API key（新裝置情境）
    private var needsAPIKeySetup: Bool {
        let hasAnyKey = LLMProviderType.allCases.contains { provider in
            !(llmManager.getAPIKey(for: provider) ?? "").isEmpty
        }
        return !hasAnyKey && llmManager.currentService == nil
    }

    var body: some View {
        Form {
            if needsAPIKeySetup {
                Section {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "key.fill")
                            .foregroundStyle(.orange)
                            .font(.title3)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("需要設定 API 金鑰")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                            Text("您的資料已透過 iCloud 同步，但 API 金鑰不會同步。請重新輸入 API 金鑰以啟用 AI 功能。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            llmSettingsSection
            advancedSection
            calorieSection
            chatSection
            MenstrualCycleSettingsSection()
            promptSection
            healthSection
            MedicationReminderSection()
            healthMetricsSection
            aboutSection

            #if DEBUG
            Section("開發者工具") {
                Button("載入截圖假資料") {
                    showSeedConfirm = true
                }
                .disabled(DemoDataSeeder.isSeeded)
                .confirmationDialog("確定要載入假資料？", isPresented: $showSeedConfirm) {
                    Button("載入") {
                        DemoDataSeeder.seed(in: modelContext)
                    }
                }

                Button("清除所有資料", role: .destructive) {
                    showClearConfirm = true
                }
                .confirmationDialog("確定要清除所有資料？此操作無法復原。", isPresented: $showClearConfirm) {
                    Button("清除", role: .destructive) {
                        DemoDataSeeder.clearAll(in: modelContext)
                    }
                }
            }
            #endif
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("設定")
        .onAppear {
            if viewModel == nil {
                viewModel = SettingsViewModel(serviceManager: llmManager)
            }
            loadSettings()
        }
    }

    // MARK: - LLM Settings

    private var llmSettingsSection: some View {
        Section("LLM 設定") {
            Picker("服務提供者", selection: $selectedProvider) {
                ForEach(LLMProviderType.allCases) { provider in
                    Text(provider.displayName).tag(provider)
                }
            }
            .onChange(of: selectedProvider) { _, newProvider in
                llmManager.setProvider(newProvider)
                loadModelForProvider(newProvider)
                connectionTestResult = nil
            }

            SecureField("API 金鑰", text: Binding(
                get: { apiKeys[selectedProvider] ?? "" },
                set: { newKey in
                    apiKeys[selectedProvider] = newKey
                    if !newKey.isEmpty {
                        try? llmManager.setAPIKey(newKey, for: selectedProvider)
                    }
                }
            ))
                .textContentType(.password)
                .autocorrectionDisabled()

            if let url = selectedProvider.apiKeyURL {
                Link(destination: url) {
                    HStack {
                        Label("取得 \(selectedProvider.displayName) API 金鑰", systemImage: "key.fill")
                        Spacer()
                        Image(systemName: "arrow.up.right.square")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            // 模型選擇
            Toggle("自訂模型名稱", isOn: $useCustomModel)

            if useCustomModel {
                TextField("輸入模型名稱", text: $customModelText)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .onChange(of: customModelText) { _, newValue in
                        if !newValue.isEmpty {
                            selectedModel = newValue
                            SyncedSettings.shared.set(newValue, forKey: "llm_model_\(selectedProvider.rawValue)")
                        }
                    }
            } else {
                Picker("模型", selection: $selectedModel) {
                    ForEach(viewModel?.availableModels(for: selectedProvider) ?? [], id: \.self) { model in
                        Text(model).tag(model)
                    }
                }
                .onChange(of: selectedModel) { _, newValue in
                    SyncedSettings.shared.set(newValue, forKey: "llm_model_\(selectedProvider.rawValue)")
                }

                // 從 API 重新取得模型列表
                Button {
                    fetchModels()
                } label: {
                    HStack {
                        Label("從 API 取得模型列表", systemImage: "arrow.clockwise")
                        Spacer()
                        if viewModel?.isFetchingModels == true {
                            ProgressView()
                        }
                    }
                }
                .disabled((apiKeys[selectedProvider] ?? "").isEmpty || viewModel?.isFetchingModels == true)
            }

            if let fetchError = viewModel?.fetchModelsError {
                Text(fetchError)
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            Button {
                testConnection()
            } label: {
                HStack {
                    Text("測試連線")
                    Spacer()
                    if isTestingConnection {
                        ProgressView()
                    } else if connectionTestResult != nil {
                        Image(systemName: connectionTestSuccess ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .foregroundStyle(connectionTestSuccess ? .green : .red)
                    }
                }
            }
            .disabled((apiKeys[selectedProvider] ?? "").isEmpty || isTestingConnection)

            if let connectionTestResult {
                Text(connectionTestResult)
                    .font(.caption)
                    .foregroundStyle(connectionTestSuccess ? .green : .red)
            }

            Button {
                testVision()
            } label: {
                HStack {
                    Text("測試 Vision")
                    Spacer()
                    if isTestingVision {
                        ProgressView()
                    } else if visionTestResult != nil {
                        Image(systemName: visionTestSuccess ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .foregroundStyle(visionTestSuccess ? .green : .red)
                    }
                }
            }
            .disabled((apiKeys[selectedProvider] ?? "").isEmpty || isTestingVision)

            if let visionTestResult {
                Text(visionTestResult)
                    .font(.caption)
                    .foregroundStyle(visionTestSuccess ? .green : .red)
            }
        }
    }

    // MARK: - Advanced Section

    private var advancedSection: some View {
        Section("進階設定") {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("請求逾時")
                    Spacer()
                    Text("\(Int(timeoutSeconds)) 秒")
                        .foregroundStyle(.secondary)
                }
                Slider(value: $timeoutSeconds, in: 60...600, step: 30)
                    .onChange(of: timeoutSeconds) { _, newValue in
                        LLMTimeoutSetting.set(newValue)
                    }
                Text("解析多張報告時建議設定較長的逾時時間")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

        }
    }

    // MARK: - Calorie Section

    private var calorieSection: some View {
        Section("熱量與水分") {
            Stepper(value: $calorieTarget, in: 1000...4000, step: 50) {
                HStack {
                    Text("每日熱量目標")
                    Spacer()
                    Text("\(calorieTarget) 大卡")
                        .foregroundStyle(.secondary)
                }
            }
            .onChange(of: calorieTarget) { _, newValue in
                DailyCalorieTargetSetting.set(newValue)
            }

            if HealthMetricSettings.isEnabled(.dietaryWater) {
                Stepper(value: $waterTarget, in: 500...5000, step: 100) {
                    HStack {
                        Text("每日水分目標")
                        Spacer()
                        Text("\(waterTarget) mL")
                            .foregroundStyle(.secondary)
                    }
                }
                .onChange(of: waterTarget) { _, newValue in
                    DailyWaterTargetSetting.set(newValue)
                }
            }

            Text("設定每日熱量攝取目標，食物分析頁面將顯示今日攝取進度")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Chat Section

    private var chatSection: some View {
        Section("AI 問答") {
            Stepper(value: $chatRetentionDays, in: 1...30) {
                HStack {
                    Text("對話歷史保留")
                    Spacer()
                    Text("\(chatRetentionDays) 天")
                        .foregroundStyle(.secondary)
                }
            }
            .onChange(of: chatRetentionDays) { _, newValue in
                ChatHistoryRetentionSetting.set(newValue)
            }

            Stepper(value: $chatHistoryCount, in: 2...50, step: 2) {
                HStack {
                    Text("對話歷史帶入")
                    Spacer()
                    Text("\(chatHistoryCount) 則")
                        .foregroundStyle(.secondary)
                }
            }
            .onChange(of: chatHistoryCount) { _, newValue in
                ChatHistoryCountSetting.set(newValue)
            }

            Button("清除所有對話", role: .destructive) {
                showClearChatConfirm = true
            }
            .confirmationDialog("確定要清除所有 AI 問答對話嗎？", isPresented: $showClearChatConfirm) {
                Button("清除", role: .destructive) {
                    clearAllChatMessages()
                }
            }

            Text("對話歷史超過保留天數後會自動清理；帶入則數越多，AI 越能理解對話脈絡，但會消耗更多 token")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Prompt Section

    private var promptSection: some View {
        Section("AI 提示詞") {
            NavigationLink {
                PromptManagementView()
            } label: {
                Label("提示詞管理", systemImage: "text.quote")
            }
        }
    }

    // MARK: - Health Section

    private var healthSection: some View {
        Section("Apple Health") {
            HStack {
                Text("授權狀態")
                Spacer()
                Text(healthKitService.isAuthorized ? String(localized: "已授權") : String(localized: "未授權"))
                    .foregroundStyle(healthKitService.isAuthorized ? .green : .secondary)
            }

            Button {
                requestHealthKitAuth()
            } label: {
                Label(healthKitService.isAuthorized ? String(localized: "重新授權") : String(localized: "要求授權"), systemImage: "heart.fill")
            }

            if let healthKitError {
                Text(healthKitError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
    }

    // MARK: - Health Metrics Section

    private var healthMetricsSection: some View {
        Section {
            metricGroup(title: "活動", metrics: HealthMetric.activityMetrics)
            metricGroup(title: "身體測量", metrics: HealthMetric.bodyMetrics)
            metricGroup(title: "心肺", metrics: HealthMetric.cardioMetrics)
            metricGroup(title: "營養", metrics: HealthMetric.nutritionMetrics)
            metricGroup(title: "其他", metrics: HealthMetric.otherMetrics)

            Text("啟用的指標會顯示在儀表板並用於 AI 分析")
                .font(.caption)
                .foregroundStyle(.secondary)
        } header: {
            Text("健康指標顯示")
        }
    }

    private func metricGroup(title: LocalizedStringKey, metrics: [HealthMetric]) -> some View {
        DisclosureGroup(title) {
            ForEach(metrics) { metric in
                Toggle(isOn: Binding(
                    get: { metricToggles[metric] ?? HealthMetricSettings.isEnabled(metric) },
                    set: { newValue in
                        metricToggles[metric] = newValue
                        HealthMetricSettings.setEnabled(metric, newValue)
                    }
                )) {
                    Label(metric.displayName, systemImage: metric.icon)
                }
            }
        }
    }

    // MARK: - About Section

    private var aboutSection: some View {
        Section("關於") {
            LabeledContent("版本", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
            LabeledContent("Build", value: Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1")

            HStack(alignment: .top) {
                Image(systemName: "lock.shield.fill")
                    .foregroundStyle(.green)
                Text("資料透過 iCloud 在您的裝置間同步，不會上傳至任何第三方伺服器。AI 分析功能使用您自行設定的 API 金鑰直接與服務提供者溝通。API 金鑰僅存於本機 Keychain，不會同步至其他裝置。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Actions

    private func loadSettings() {
        // 載入所有 provider 的 API key
        for provider in LLMProviderType.allCases {
            apiKeys[provider] = llmManager.getAPIKey(for: provider) ?? ""
        }

        // 先載入 provider（不觸發 onChange，因為是初始設定）
        let savedProvider = llmManager.currentProvider
        selectedProvider = savedProvider
        loadModelForProvider(savedProvider)

        // 載入指標開關
        for metric in HealthMetric.allCases {
            metricToggles[metric] = HealthMetricSettings.isEnabled(metric)
        }
    }

    private func loadModelForProvider(_ provider: LLMProviderType) {
        if let savedModel = SyncedSettings.shared.string(forKey: "llm_model_\(provider.rawValue)"),
           !savedModel.isEmpty {
            let knownModels = viewModel?.availableModels(for: provider) ?? []
            if knownModels.contains(savedModel) {
                selectedModel = savedModel
                useCustomModel = false
                customModelText = ""
            } else {
                selectedModel = savedModel
                customModelText = savedModel
                useCustomModel = true
            }
        } else {
            selectedModel = provider.defaultModel
            useCustomModel = false
            customModelText = ""
        }
    }

    private func fetchModels() {
        Task {
            await viewModel?.fetchModels(for: selectedProvider, apiKey: apiKeys[selectedProvider])
        }
    }

    private func testConnection() {
        isTestingConnection = true
        connectionTestResult = nil

        Task {
            do {
                guard let service = llmManager.currentService else {
                    throw LLMError.invalidAPIKey
                }

                let request = LLMRequest(
                    messages: [LLMChatMessage(role: .user, text: "Hello")],
                    model: selectedModel,
                    maxTokens: 10
                )
                _ = try await service.sendRequest(request)

                connectionTestResult = String(localized: "連線成功")
                connectionTestSuccess = true
            } catch {
                connectionTestResult = String(localized: "連線失敗：\(error.localizedDescription)")
                connectionTestSuccess = false
            }

            isTestingConnection = false
        }
    }

    private func testVision() {
        isTestingVision = true
        visionTestResult = nil

        Task {
            do {
                guard let service = llmManager.currentService else {
                    throw LLMError.invalidAPIKey
                }

                // 產生 1x1 紅色 JPEG 測試圖片
                let renderer = UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1))
                let testImageData = renderer.jpegData(withCompressionQuality: 0.5) { ctx in
                    UIColor.red.setFill()
                    ctx.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
                }

                let request = LLMRequest(
                    messages: [
                        LLMChatMessage(role: .user, content: [
                            .text("Describe this image in one word."),
                            .imageData(testImageData, mimeType: "image/jpeg")
                        ])
                    ],
                    model: selectedModel,
                    maxTokens: 10
                )
                _ = try await service.sendVisionRequest(request)

                visionTestResult = String(localized: "此模型支援圖片辨識")
                visionTestSuccess = true
            } catch {
                visionTestResult = String(localized: "此模型可能不支援圖片辨識：\(error.localizedDescription)")
                visionTestSuccess = false
            }

            isTestingVision = false
        }
    }

    private func clearAllChatMessages() {
        let descriptor = FetchDescriptor<ChatMessage>()
        if let messages = try? modelContext.fetch(descriptor) {
            for message in messages {
                modelContext.delete(message)
            }
            try? modelContext.save()
        }
    }

    private func requestHealthKitAuth() {
        Task {
            do {
                try await healthKitService.requestAuthorization()
                healthKitService.isAuthorized = true
                healthKitError = nil
            } catch {
                healthKitError = error.localizedDescription
            }
        }
    }
}

#Preview {
    NavigationStack {
        SettingsView()
    }
    .environment(LLMServiceManager())
    .environment(HealthKitService())
}
