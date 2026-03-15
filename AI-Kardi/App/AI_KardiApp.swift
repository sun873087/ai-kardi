import SwiftUI
import SwiftData

@main
struct AI_KardiApp: App {
    let modelContainer: ModelContainer
    @State private var llmServiceManager = LLMServiceManager()
    @State private var healthKitService = HealthKitService()
    @State private var weatherService = WeatherService()
    @State private var menstrualCycleService = MenstrualCycleService()

    init() {
        do {
            let schema = Schema([
                HealthReport.self,
                HealthItem.self,
                FoodRecord.self,
                AIAnalysisRecord.self,
                WeeklyReport.self,
                PeriodRecord.self,
                PeriodDayLog.self,
                DailySymptomLog.self,
                ChatMessage.self
            ])
            let config = ModelConfiguration(
                "AIKardiStore",
                schema: schema,
                isStoredInMemoryOnly: false,
                cloudKitDatabase: .private("iCloud.com.aikardi.app")
            )
            modelContainer = try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }

        // Register background tasks
        WeeklyHealthSyncTask.registerTask()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(llmServiceManager)
                .environment(healthKitService)
                .environment(weatherService)
                .environment(menstrualCycleService)
                .task {
                    migrateHealthItemSortOrder()
                    migrateToCloudKit()
                    cleanExpiredChatMessages()
                }
        }
        .modelContainer(modelContainer)
    }

    /// 既有 HealthItem 遷移：用 catalog 重新匹配，更新名稱和排序
    private func migrateHealthItemSortOrder() {
        let migrationKey = "healthItemSortOrderMigrationV1"
        guard !UserDefaults.standard.bool(forKey: migrationKey) else { return }

        let context = modelContainer.mainContext
        let descriptor = FetchDescriptor<HealthItem>(
            predicate: #Predicate { $0.sortOrder == 9999 }
        )

        guard let items = try? context.fetch(descriptor), !items.isEmpty else {
            UserDefaults.standard.set(true, forKey: migrationKey)
            return
        }

        for item in items {
            HealthItemNormalizer.renormalize(item)
        }

        try? context.save()
        UserDefaults.standard.set(true, forKey: migrationKey)
    }

    /// 清理過期的聊天訊息
    private func cleanExpiredChatMessages() {
        let retentionDays = ChatHistoryRetentionSetting.days
        let cutoff = Calendar.current.date(byAdding: .day, value: -retentionDays, to: Date()) ?? Date()
        let context = modelContainer.mainContext
        let descriptor = FetchDescriptor<ChatMessage>(
            predicate: #Predicate<ChatMessage> { $0.createdAt < cutoff }
        )
        guard let expired = try? context.fetch(descriptor), !expired.isEmpty else { return }
        for message in expired {
            context.delete(message)
        }
        try? context.save()
    }

    /// 首次升級至 CloudKit：將舊 local store 資料遷移到新的 CloudKit store
    private func migrateToCloudKit() {
        let migrationKey = "cloudKitMigrationV1"
        guard !UserDefaults.standard.bool(forKey: migrationKey) else { return }

        // 嘗試讀取舊的 local store（無 name、無 CloudKit）
        let schema = Schema([
            HealthReport.self, HealthItem.self, FoodRecord.self,
            AIAnalysisRecord.self, WeeklyReport.self,
            PeriodRecord.self, PeriodDayLog.self, DailySymptomLog.self
        ])

        let oldConfig = ModelConfiguration(isStoredInMemoryOnly: false)

        guard let oldContainer = try? ModelContainer(for: schema, configurations: [oldConfig]) else {
            UserDefaults.standard.set(true, forKey: migrationKey)
            return
        }

        let oldContext = oldContainer.mainContext

        // 若舊 store 有資料，逐一複製到新 CloudKit store
        let newContext = modelContainer.mainContext
        var hasMigrated = false

        if let reports = try? oldContext.fetch(FetchDescriptor<HealthReport>()),
           !reports.isEmpty {
            for report in reports {
                let newReport = HealthReport(
                    id: report.id, reportDate: report.reportDate, year: report.year,
                    hospitalName: report.hospitalName, sourceType: report.sourceType,
                    originalImageData: report.originalImageData, notes: report.notes,
                    createdAt: report.createdAt
                )
                newContext.insert(newReport)

                for item in report.items {
                    let newItem = HealthItem(
                        id: item.id, itemName: item.itemName, itemNameEN: item.itemNameEN,
                        category: item.category, value: item.value, valueString: item.valueString,
                        unit: item.unit, referenceRange: item.referenceRange, status: item.status,
                        sortOrder: item.sortOrder, report: newReport
                    )
                    newContext.insert(newItem)
                }
            }
            hasMigrated = true
        }

        if let foods = try? oldContext.fetch(FetchDescriptor<FoodRecord>()),
           !foods.isEmpty {
            for food in foods {
                let newFood = FoodRecord(
                    id: food.id, imageData: food.imageData, analysisResult: food.analysisResult,
                    estimatedCalories: food.estimatedCalories, suggestions: food.suggestions,
                    analysisJSON: food.analysisJSON, createdAt: food.createdAt
                )
                newContext.insert(newFood)
            }
            hasMigrated = true
        }

        if let records = try? oldContext.fetch(FetchDescriptor<AIAnalysisRecord>()),
           !records.isEmpty {
            for record in records {
                let newRecord = AIAnalysisRecord(
                    id: record.id, analysisType: record.analysisType,
                    provider: record.provider, prompt: record.prompt,
                    response: record.response, createdAt: record.createdAt
                )
                newContext.insert(newRecord)
            }
            hasMigrated = true
        }

        if let weeklyReports = try? oldContext.fetch(FetchDescriptor<WeeklyReport>()),
           !weeklyReports.isEmpty {
            for report in weeklyReports {
                let newReport = WeeklyReport(
                    id: report.id, weekStartDate: report.weekStartDate,
                    weekEndDate: report.weekEndDate, content: report.content,
                    provider: report.provider, createdAt: report.createdAt
                )
                newContext.insert(newReport)
            }
            hasMigrated = true
        }

        if let periods = try? oldContext.fetch(FetchDescriptor<PeriodRecord>()),
           !periods.isEmpty {
            for period in periods {
                let newPeriod = PeriodRecord(
                    id: period.id, startDate: period.startDate,
                    endDate: period.endDate, createdAt: period.createdAt
                )
                newContext.insert(newPeriod)

                for log in period.dayLogs {
                    let newLog = PeriodDayLog(
                        id: log.id, date: log.date,
                        flowIntensity: log.flowIntensity,
                        periodRecord: newPeriod, createdAt: log.createdAt
                    )
                    newContext.insert(newLog)
                }
            }
            hasMigrated = true
        }

        if let symptoms = try? oldContext.fetch(FetchDescriptor<DailySymptomLog>()),
           !symptoms.isEmpty {
            for symptom in symptoms {
                let newSymptom = DailySymptomLog(
                    id: symptom.id, date: symptom.date,
                    symptoms: symptom.symptoms,
                    cervicalMucus: symptom.cervicalMucus,
                    ovulationTestResult: symptom.ovulationTestResult,
                    basalBodyTemperature: symptom.basalBodyTemperature,
                    notes: symptom.notes, createdAt: symptom.createdAt
                )
                newContext.insert(newSymptom)
            }
            hasMigrated = true
        }

        if hasMigrated {
            try? newContext.save()
        }

        UserDefaults.standard.set(true, forKey: migrationKey)
    }
}
