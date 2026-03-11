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
                DailySymptomLog.self
            ])
            let config = ModelConfiguration(isStoredInMemoryOnly: false)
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
}
