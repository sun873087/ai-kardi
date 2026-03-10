import SwiftUI
import SwiftData

@main
struct AI_KardiApp: App {
    let modelContainer: ModelContainer
    @State private var llmServiceManager = LLMServiceManager()
    @State private var healthKitService = HealthKitService()
    @State private var weatherService = WeatherService()

    init() {
        do {
            let schema = Schema([
                HealthReport.self,
                HealthItem.self,
                FoodRecord.self,
                AIAnalysisRecord.self,
                WeeklyReport.self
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
        }
        .modelContainer(modelContainer)
    }
}
