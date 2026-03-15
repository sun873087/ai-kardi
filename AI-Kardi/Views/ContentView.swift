import SwiftUI

struct ContentView: View {

    @AppStorage("menstrualCycle_isEnabled") private var isCycleEnabled = false
    @State private var selectedTab: Int = {
        if let arg = ProcessInfo.processInfo.arguments.first(where: { $0.hasPrefix("--tab=") }),
           let value = Int(arg.replacingOccurrences(of: "--tab=", with: "")) {
            return value
        }
        return 0
    }()

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                HealthDashboardView()
            }
            .tabItem {
                Label("健康儀表板", systemImage: "heart.text.square")
            }
            .tag(0)

            NavigationStack {
                FoodAnalysisView()
            }
            .tabItem {
                Label("食物分析", systemImage: "fork.knife")
            }
            .tag(1)

            NavigationStack {
                AIInsightView()
            }
            .tabItem {
                Label("AI 洞察", systemImage: "sparkles.rectangle.stack")
            }
            .tag(2)

            NavigationStack {
                ReportListView()
            }
            .tabItem {
                Label("健檢報告", systemImage: "doc.text.magnifyingglass")
            }
            .tag(3)

            if isCycleEnabled {
                NavigationStack {
                    MenstrualCycleTabView()
                }
                .tabItem {
                    Label("經期追蹤", systemImage: "calendar.circle")
                }
                .tag(4)
            }
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [HealthReport.self, FoodRecord.self, WeeklyReport.self, ChatMessage.self], inMemory: true)
}
